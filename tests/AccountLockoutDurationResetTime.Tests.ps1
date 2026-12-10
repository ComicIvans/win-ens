###############################################################################
# AccountLockoutDurationResetTime.Tests.ps1
# Pester 5+ tests for the custom account lockout policy (shared catalog).
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery {
  . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
  Import-WinEnsForTest

  $policyFiles = Get-ChildItem -Path (Join-Path $PSScriptRoot '..\Policies'), (Join-Path $PSScriptRoot '..\Profiles') -Recurse -Filter 'AccountLockoutDurationResetTime.ps1' |
    ForEach-Object { @{ Path = $_.FullName; ProfileName = $_.Directory.Parent.Name } }
}

# The code inside InModuleScope cannot see the variables of BeforeDiscovery: the list of files is passed as a parameter
InModuleScope WinEns -Parameters @{ PolicyFiles = $policyFiles } {
  BeforeAll { Reset-WinEnsState }

  Describe 'AccountLockoutDurationResetTime (<ProfileName>)' -ForEach $PolicyFiles {
    BeforeAll {
      # The policy is dot-sourced in the scope of the module, as Invoke-Group does. The secedit helpers are module functions
      . $Path
      $script:Config = @{ EnforceMinimumPolicyValues = $false }
      $GroupName = 'OP_ACC_6'
      $PolicyInfo = [PSCustomObject]@{ Name = 'AccountLockoutDurationResetTime' }
    }

    AfterAll {
      # Module variables are reset, never removed (StrictMode throws when a removed variable is read)
      $script:Config = $null
    }

    BeforeEach {
      $Script:Applied = New-Object System.Collections.Generic.List[string]
      # LockoutBadCount is the threshold of AccountLockoutThreshold: without it (or with 0) the policy cannot comply
      $Script:Lines = @('[System Access]', 'LockoutBadCount = 5', 'LockoutDuration = 30', 'ResetLockoutCount = 30')
      Mock Export-SecurityPolicyLines { return , $Script:Lines }
      Mock Invoke-SecurityTemplate { foreach ($key in $Settings.Keys) { $Script:Applied.Add("$key=$($Settings[$key])") } }
      # Read when the profile is applied (warning about the emergency administrator account); never read from the computer
      $Script:Admins = [PSCustomObject]@{ EnabledAdministrators = @('Administrador', 'Emergencia'); OtherMembers = @(); Error = $null }
      Mock Get-LocalAdministratorStatus { $Script:Admins }
    }

    It 'is valid with duration -1 and a reset time of at least 15 minutes' {
      $Script:Lines = @('[System Access]', 'LockoutBadCount = 5', 'LockoutDuration = -1', 'ResetLockoutCount = 15')
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeTrue
    }

    It 'is not valid with a reset time of 0' {
      $Script:Lines = @('[System Access]', 'LockoutBadCount = 5', 'LockoutDuration = -1', 'ResetLockoutCount = 0')
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeFalse
    }

    It 'is not valid when the values are missing' {
      $Script:Lines = @('[System Access]')
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeFalse
    }

    It 'applies each value with its own minimal template' {
      Set-Policy
      $Script:Applied | Should -Be @('LockoutDuration=-1', 'ResetLockoutCount=15')
    }

    It 'restores the reset time first when the original duration is shorter than the current reset time' {
      $Script:Lines = @('[System Access]', 'LockoutBadCount = 5', 'LockoutDuration = -1', 'ResetLockoutCount = 15')
      $Backup = @{ AccountLockoutDurationResetTime = @{ LockoutDuration = 10; ResetLockoutCount = 5 } }
      Restore-Policy
      $Script:Applied | Should -Be @('ResetLockoutCount=5', 'LockoutDuration=10')
    }

    It 'does not apply values that were not defined originally' {
      $Backup = @{ AccountLockoutDurationResetTime = @{ LockoutDuration = $null; ResetLockoutCount = $null } }
      Restore-Policy
      $Script:Applied | Should -BeNullOrEmpty
    }

    It 'refuses manipulated backup values' {
      $Backup = @{ AccountLockoutDurationResetTime = @{ LockoutDuration = "10`r`n[Privilege Rights]"; ResetLockoutCount = 5 } }
      { Restore-Policy } | Should -Throw
      Should -Invoke Invoke-SecurityTemplate -Times 0 -Exactly
    }

    It 'refuses a backup entry that is not a dictionary' {
      $Backup = @{ AccountLockoutDurationResetTime = 'abc' }
      { Restore-Policy } | Should -Throw
    }

    It 'reports a restored policy when the values match the backup' {
      $script:Info = @{ Action = 'Restore' }
      $Backup = @{ AccountLockoutDurationResetTime = @{ LockoutDuration = 30; ResetLockoutCount = 30 } }
      Assert-Policy | Should -BeTrue
      $Backup = @{ AccountLockoutDurationResetTime = @{ LockoutDuration = 60; ResetLockoutCount = 30 } }
      Assert-Policy | Should -BeFalse
      $script:Info = $null
    }

    It 'reports values that were not defined originally only when the original threshold was not 0' {
      $script:Info = @{ Action = 'Restore' }
      $Script:Lines = @('[System Access]', 'LockoutBadCount = 5', 'LockoutDuration = -1', 'ResetLockoutCount = 15')
      Initialize-Policy
      $Backup = @{ AccountLockoutDurationResetTime = @{ LockoutDuration = $null; ResetLockoutCount = $null }; AccountLockoutThreshold = 0 }
      Assert-Policy | Should -BeTrue
      # RestoreUnavailable is only added to the metadata when it applies (reading a missing property throws in StrictMode)
      [bool](Get-PropertyValue $PolicyMeta 'RestoreUnavailable') | Should -BeFalse
      $Backup['AccountLockoutThreshold'] = 5
      Assert-Policy | Should -BeTrue
      $PolicyMeta.RestoreUnavailable | Should -BeTrue
      $PolicyMeta.RestoreUnavailableReason | Should -Match 'secedit'
      $script:Info = $null
    }

    It 'is not valid when the lockout threshold is <Case>, and shows the threshold' -ForEach @(
      @{ Case = '0'; Line = 'LockoutBadCount = 0' }
      @{ Case = 'not defined'; Line = $null }
    ) {
      $Script:Lines = @('[System Access]', 'LockoutDuration = -1', 'ResetLockoutCount = 15') + @($Line | Where-Object { $_ })
      Mock Show-TableRow { }
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeFalse
      $PolicyMeta.ThresholdDisabled | Should -BeTrue
      # Not a manual action yet: at plan time AccountLockoutThreshold, earlier in the group, may still fix the threshold
      $PolicyMeta.RequiresManualAction | Should -BeFalse
      $PolicyMeta.ManualActionOnly | Should -BeFalse
      Test-Policy
      Should -Invoke Show-TableRow -Times 1 -ParameterFilter { $CurrentValue -match 'Umbral=' -and $ExpectedValue -match 'Umbral>0' }
    }

    It 'reports a threshold of 0 that persists after Set as a manual action instead of retrying' {
      $script:Info = @{ Action = 'Set' }
      $Script:Lines = @('[System Access]', 'LockoutBadCount = 0', 'LockoutDuration = 30', 'ResetLockoutCount = 30')
      Initialize-Policy
      Set-Policy
      $PolicyMeta.RequiresManualAction | Should -BeTrue
      $PolicyMeta.ManualActionReason | Should -Match 'AccountLockoutThreshold'
      # The values of this policy now comply: nothing else can be changed, so Assert reports it without retrying
      $Script:Lines = @('[System Access]', 'LockoutBadCount = 0', 'LockoutDuration = -1', 'ResetLockoutCount = 15')
      Assert-Policy | Should -BeFalse
      $PolicyMeta.RequiresManualAction | Should -BeTrue
      $PolicyMeta.ManualActionOnly | Should -BeTrue
      $script:Info = $null
    }

    It 'is not a manual action when the threshold was fixed by an earlier policy before the check' {
      $script:Info = @{ Action = 'Set' }
      $Script:Lines = @('[System Access]', 'LockoutBadCount = 5', 'LockoutDuration = -1', 'ResetLockoutCount = 15')
      Assert-Policy | Should -BeTrue
      $PolicyMeta.RequiresManualAction | Should -BeFalse
      $script:Info = $null
    }

    It 'does not use the threshold when checking a restore (a threshold of 0 may be the original value)' {
      $script:Info = @{ Action = 'Restore' }
      $Script:Lines = @('[System Access]', 'LockoutBadCount = 0', 'LockoutDuration = 30', 'ResetLockoutCount = 30')
      $Backup = @{ AccountLockoutDurationResetTime = @{ LockoutDuration = 30; ResetLockoutCount = 30 }; AccountLockoutThreshold = 0 }
      Assert-Policy | Should -BeTrue
      $script:Info = $null
    }

    It 'treats a duration of -1 as the longest duration with the GreaterOrEqual method' {
      $saved = @{ Method = $PolicyMeta.DurationComparisonMethod; Expected = $PolicyMeta.DurationExpectedValue }
      try {
        $PolicyMeta.DurationComparisonMethod = 'GreaterOrEqual'
        $PolicyMeta.DurationExpectedValue = 15
        $Script:Lines = @('[System Access]', 'LockoutBadCount = 5', 'LockoutDuration = -1', 'ResetLockoutCount = 15')
        Initialize-Policy
        $PolicyMeta.IsValid | Should -BeTrue
        $Script:Lines = @('[System Access]', 'LockoutBadCount = 5', 'LockoutDuration = 10', 'ResetLockoutCount = 15')
        Initialize-Policy
        $PolicyMeta.IsValid | Should -BeFalse
        $Script:Lines = @('[System Access]', 'LockoutBadCount = 5', 'LockoutDuration = 30', 'ResetLockoutCount = 15')
        Initialize-Policy
        $PolicyMeta.IsValid | Should -BeTrue
      }
      finally {
        $PolicyMeta.DurationComparisonMethod = $saved.Method
        $PolicyMeta.DurationExpectedValue = $saved.Expected
      }
    }

    It 'treats a duration of -1 as longer than any limit with the LessOrEqual method' {
      $saved = @{ Method = $PolicyMeta.DurationComparisonMethod; Expected = $PolicyMeta.DurationExpectedValue }
      try {
        $PolicyMeta.DurationComparisonMethod = 'LessOrEqual'
        $PolicyMeta.DurationExpectedValue = 60
        $Script:Lines = @('[System Access]', 'LockoutBadCount = 5', 'LockoutDuration = -1', 'ResetLockoutCount = 15')
        Initialize-Policy
        $PolicyMeta.IsValid | Should -BeFalse
      }
      finally {
        $PolicyMeta.DurationComparisonMethod = $saved.Method
        $PolicyMeta.DurationExpectedValue = $saved.Expected
      }
    }

    It 'declares ResetAllowedValues and evaluates the reset time with the AllowedValues method' {
      Test-HasProperty $PolicyMeta 'ResetAllowedValues' | Should -BeTrue
      $saved = @{ Method = $PolicyMeta.ResetComparisonMethod; Allowed = $PolicyMeta.ResetAllowedValues; Expected = $PolicyMeta.ResetExpectedValue }
      try {
        $PolicyMeta.ResetComparisonMethod = 'AllowedValues'
        $PolicyMeta.ResetAllowedValues = @(15, 30)
        $PolicyMeta.ResetExpectedValue = 15
        $Script:Lines = @('[System Access]', 'LockoutBadCount = 5', 'LockoutDuration = -1', 'ResetLockoutCount = 30')
        Initialize-Policy
        $PolicyMeta.IsValid | Should -BeTrue
        $Script:Lines = @('[System Access]', 'LockoutBadCount = 5', 'LockoutDuration = -1', 'ResetLockoutCount = 20')
        Initialize-Policy
        $PolicyMeta.IsValid | Should -BeFalse
      }
      finally {
        $PolicyMeta.ResetComparisonMethod = $saved.Method
        $PolicyMeta.ResetAllowedValues = $saved.Allowed
        $PolicyMeta.ResetExpectedValue = $saved.Expected
      }
    }

    It 'warns before applying the profile when fewer than two local administrator accounts are enabled' {
      $script:Info = @{ Action = 'Set' }
      $Script:Admins = [PSCustomObject]@{ EnabledAdministrators = @('Administrador'); OtherMembers = @('DOMINIO\Admins. del dominio'); Error = $null }
      Initialize-Policy
      $PolicyMeta.SetNotice | Should -Match "Solo hay 1 cuenta"
      $PolicyMeta.SetNotice | Should -Match "'Administrador'"
      $PolicyMeta.SetNotice | Should -Match 'emergencia'
      $PolicyMeta.SetNotice | Should -Match 'DOMINIO'
      $script:Info = $null
    }

    It 'does not warn about administrator accounts when there are at least two, when the check is not a Set, or when the policy complies' {
      $script:Info = @{ Action = 'Set' }
      Initialize-Policy
      $PolicyMeta.SetNotice | Should -BeNullOrEmpty
      $Script:Admins = [PSCustomObject]@{ EnabledAdministrators = @('Administrador'); OtherMembers = @(); Error = $null }
      $Script:Lines = @('[System Access]', 'LockoutBadCount = 5', 'LockoutDuration = -1', 'ResetLockoutCount = 15')
      Initialize-Policy
      $PolicyMeta.SetNotice | Should -BeNullOrEmpty
      $script:Info = @{ Action = 'Test' }
      $Script:Lines = @('[System Access]', 'LockoutBadCount = 5', 'LockoutDuration = 30', 'ResetLockoutCount = 30')
      Initialize-Policy
      $PolicyMeta.SetNotice | Should -BeNullOrEmpty
      Should -Invoke Get-LocalAdministratorStatus -Times 1 -Exactly
      $script:Info = $null
    }

    It 'warns when the administrator accounts cannot be checked' {
      $script:Info = @{ Action = 'Set' }
      $Script:Admins = [PSCustomObject]@{ EnabledAdministrators = @(); OtherMembers = @(); Error = 'acceso denegado' }
      Initialize-Policy
      $PolicyMeta.SetNotice | Should -Match 'No se ha podido comprobar'
      $script:Info = $null
    }
  }
}
