###############################################################################
# AccountLockoutDurationResetTime.Tests.ps1
# Pester 5+ tests for the custom account lockout policy (shared catalog).
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery {
  $policyFiles = Get-ChildItem -Path (Join-Path $PSScriptRoot '..\Policies'), (Join-Path $PSScriptRoot '..\Profiles') -Recurse -Filter 'AccountLockoutDurationResetTime.ps1' |
    ForEach-Object { @{ Path = $_.FullName; ProfileName = $_.Directory.Parent.Name } }
}

Describe 'AccountLockoutDurationResetTime (<ProfileName>)' -ForEach $policyFiles {
  BeforeAll {
    . (Join-Path $PSScriptRoot '..\Modules\PolicyExecutor.ps1')
    . $Path
    $Global:Config = @{ EnforceMinimumPolicyValues = $false }
    $GroupName = 'OP_ACC_6'
    $PolicyInfo = [PSCustomObject]@{ Name = 'AccountLockoutDurationResetTime' }
  }

  AfterAll {
    Remove-Variable -Name Config -Scope Global -ErrorAction SilentlyContinue
  }

  BeforeEach {
    $Script:Applied = New-Object System.Collections.Generic.List[string]
    $Script:Lines = @('[System Access]', 'LockoutDuration = 30', 'ResetLockoutCount = 30')
    Mock Export-SecurityPolicyLines { return , $Script:Lines }
    Mock Invoke-SecurityTemplate { foreach ($key in $Settings.Keys) { $Script:Applied.Add("$key=$($Settings[$key])") } }
  }

  It 'is valid with duration -1 and a reset time of at least 15 minutes' {
    $Script:Lines = @('[System Access]', 'LockoutDuration = -1', 'ResetLockoutCount = 15')
    Initialize-Policy
    $PolicyMeta.IsValid | Should -BeTrue
  }

  It 'is not valid with a reset time of 0' {
    $Script:Lines = @('[System Access]', 'LockoutDuration = -1', 'ResetLockoutCount = 0')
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
    $Script:Lines = @('[System Access]', 'LockoutDuration = -1', 'ResetLockoutCount = 15')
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
    $Global:Info = @{ Action = 'Restore' }
    $Backup = @{ AccountLockoutDurationResetTime = @{ LockoutDuration = 30; ResetLockoutCount = 30 } }
    Assert-Policy | Should -BeTrue
    $Backup = @{ AccountLockoutDurationResetTime = @{ LockoutDuration = 60; ResetLockoutCount = 30 } }
    Assert-Policy | Should -BeFalse
    Remove-Variable -Name Info -Scope Global
  }

  It 'reports values that were not defined originally only when the original threshold was not 0' {
    $Global:Info = @{ Action = 'Restore' }
    $Script:Lines = @('[System Access]', 'LockoutDuration = -1', 'ResetLockoutCount = 15')
    Initialize-Policy
    $Backup = @{ AccountLockoutDurationResetTime = @{ LockoutDuration = $null; ResetLockoutCount = $null }; AccountLockoutThreshold = 0 }
    Assert-Policy | Should -BeTrue
    [bool]$PolicyMeta.RestoreUnavailable | Should -BeFalse
    $Backup['AccountLockoutThreshold'] = 5
    Assert-Policy | Should -BeTrue
    $PolicyMeta.RestoreUnavailable | Should -BeTrue
    $PolicyMeta.RestoreUnavailableReason | Should -Match 'secedit'
    Remove-Variable -Name Info -Scope Global
  }
}
