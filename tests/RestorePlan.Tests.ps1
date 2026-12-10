###############################################################################
# RestorePlan.Tests.ps1
# Pester 5+ tests for the RestorePending action: before a restore, each policy
# reports whether restoring it would change anything, so that policies that
# already have the value of the backup are neither copied nor restored.
# Nothing is read from or changed on the computer.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery {
  . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
  Import-WinEnsForTest
}

InModuleScope WinEns {
  BeforeAll {
    Reset-WinEnsState

    # Stand-ins for the module functions that write to the console or end the execution
    Mock Show-Info { }
    Mock Show-Success { }
    Mock Show-Warning { $Script:Warnings.Add($Message) }
    Mock Exit-WithError { $Script:Errors.Add($Message) }
    # Add-ManualAction saves the run JSON, which these tests do not open
    Mock Save-GlobalInfo { }

    $script:Config = [PSCustomObject]@{ EnforceMinimumPolicyValues = $false }
    $policyInfo = [PSCustomObject]@{ Name = 'P' }
  }

  AfterAll {
    Reset-WinEnsState
  }

  Describe 'RestorePending' {
    BeforeEach {
      $Script:Warnings = New-Object System.Collections.Generic.List[string]
      $Script:Errors = New-Object System.Collections.Generic.List[string]
      $script:Info = [PSCustomObject]@{ Action = 'Restore'; AppliedChanges = 0; ManualActions = @() }
    }

    Context 'Registry' {
      BeforeEach {
        $meta = [PSCustomObject]@{
          Name = 'P'; Type = 'Registry'; Path = 'HKLM:\SOFTWARE\WinEnsTest'; Property = 'Value'; ValueKind = 'DWord'
          ExpectedValue = 1; ComparisonMethod = 'AllowedValues'; AllowedValues = @(1); CurrentValue = 1; IsValid = $true; Initialized = $true
        }
      }

      It 'is pending only when the current value differs from the backup (<Case>)' -ForEach @(
        @{ Case = 'same value'; Saved = 1; Expected = $false }
        @{ Case = 'other value'; Saved = 0; Expected = $true }
        @{ Case = 'value did not exist'; Saved = $null; Expected = $true }
      ) {
        Invoke-RegistryPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ P = $Saved } -Action 'RestorePending'
        $meta.RestorePending | Should -Be $Expected
        $script:Info.AppliedChanges | Should -Be 0
      }

      It 'compares ExactSet policies as sets' {
        $meta.ComparisonMethod = 'ExactSet'
        $meta.ValueKind = 'String'
        $meta.CurrentValue = 'b, a'
        Invoke-RegistryPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ P = 'a,b' } -Action 'RestorePending'
        $meta.RestorePending | Should -BeFalse
        $meta.RestoreUnavailable | Should -BeFalse
      }

      It 'does not take a missing ExactSet value for an empty list (<Case>)' -ForEach @(
        @{ Case = 'the value did not exist and applying the profile created it empty'; Current = @(); Saved = $null; Expected = $true }
        @{ Case = 'the value was empty and applying the profile removed it'; Current = $null; Saved = @(); Expected = $true }
        @{ Case = 'the value does not exist, as in the backup'; Current = $null; Saved = $null; Expected = $false }
        @{ Case = 'the value is empty, as in the backup'; Current = @(); Saved = @(); Expected = $false }
      ) {
        $meta.ComparisonMethod = 'ExactSet'
        $meta.ValueKind = 'MultiString'
        $meta.ExpectedValue = @()
        $meta.CurrentValue = $Current
        Invoke-RegistryPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ P = $Saved } -Action 'RestorePending'
        $meta.RestorePending | Should -Be $Expected
      }
    }

    Context 'Security' {
      BeforeEach {
        $meta = [PSCustomObject]@{
          Name = 'P'; Type = 'Security'; Area = 'System Access'; Property = 'MinimumPasswordLength'
          ExpectedValue = 12; ComparisonMethod = 'GreaterOrEqual'; CurrentValue = 12; IsValid = $true; Initialized = $true
        }
      }

      It 'is pending when the value differs from the backup' {
        Invoke-SecurityPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ P = 8 } -Action 'RestorePending'
        $meta.RestorePending | Should -BeTrue
      }

      It 'is not pending when the value matches the backup' {
        Invoke-SecurityPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ P = 12 } -Action 'RestorePending'
        $meta.RestorePending | Should -BeFalse
      }

      It 'warns, without planning it, when the original value cannot be removed with secedit' {
        Invoke-SecurityPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ P = $null } -Action 'RestorePending'
        $meta.RestorePending | Should -BeFalse
        $meta.RestoreUnavailable | Should -BeTrue
        $Script:Warnings | Should -Match 'no se puede eliminar con secedit'
        @($script:Info.ManualActions).Count | Should -Be 1
        $script:Info.ManualActions[0].Reason | Should -Match 'no se puede eliminar con secedit'
      }

      It 'plans an empty user right, which secedit can restore' {
        $meta.Area = 'Privilege Rights'
        $meta.Property = 'SeDenyRemoteInteractiveLogonRight'
        $meta.CurrentValue = @('*S-1-1-0')
        Invoke-SecurityPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ P = $null } -Action 'RestorePending'
        $meta.RestorePending | Should -BeTrue
      }
    }

    Context 'Service' {
      BeforeEach {
        $meta = [PSCustomObject]@{
          Name = 'P'; Type = 'Service'; ServiceName = 'WinEnsTest'; ExpectedValue = 'Disabled'; CurrentValue = 'Disabled'; IsValid = $true; Initialized = $true
        }
      }

      It 'returns <Expected> for <Case>' -ForEach @(
        @{ Case = 'the same start type'; Saved = 'Disabled'; Expected = $false }
        @{ Case = 'the same start type as a number'; Saved = 4; Expected = $false }
        @{ Case = 'another start type'; Saved = 'Manual'; Expected = $true }
        @{ Case = 'an invalid start type, which the restore reports'; Saved = 'Bogus'; Expected = $true }
      ) {
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ P = $Saved } -Action 'RestorePending'
        $meta.RestorePending | Should -Be $Expected
      }

      It 'warns, without planning it, when the backup has no value for the service' {
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ P = $null } -Action 'RestorePending'
        $meta.RestorePending | Should -BeFalse
        $meta.RestoreUnavailable | Should -BeTrue
        $Script:Warnings | Should -Match 'no contiene un valor'
        @($script:Info.ManualActions | Where-Object { $_.Policy -eq 'P' }).Count | Should -Be 1
      }
    }

    Context 'Self-describing backup entries (format 3)' {
      # The entry records the setting it was taken from. When it matches the current definition, the stored value is
      # compared as a plain value would be. When the definition has changed since the backup (another registry path,
      # security setting or service), nothing is planned for the new setting and a manual action is reported
      BeforeEach {
        $registryMeta = [PSCustomObject]@{
          Name = 'P'; Type = 'Registry'; Path = 'HKLM:\SOFTWARE\WinEnsTest'; Property = 'Value'; ValueKind = 'DWord'
          ExpectedValue = 1; ComparisonMethod = 'AllowedValues'; AllowedValues = @(1); CurrentValue = 1; IsValid = $true; Initialized = $true
        }
        $securityMeta = [PSCustomObject]@{
          Name = 'P'; Type = 'Security'; Area = 'System Access'; Property = 'MinimumPasswordLength'
          ExpectedValue = 12; ComparisonMethod = 'GreaterOrEqual'; CurrentValue = 12; IsValid = $true; Initialized = $true
        }
        $serviceMeta = [PSCustomObject]@{
          Name = 'P'; Type = 'Service'; ServiceName = 'WinEnsTest'; ExpectedValue = 'Disabled'; CurrentValue = 'Disabled'; IsValid = $true; Initialized = $true
        }
      }

      It 'Registry: is pending only when the stored value differs (<Case>)' -ForEach @(
        @{ Case = 'same value'; Saved = 1; Expected = $false }
        @{ Case = 'other value'; Saved = 0; Expected = $true }
      ) {
        $entry = @{ WinEnsBackupEntry = 3; Value = $Saved; Exists = $true; Path = 'HKLM:\SOFTWARE\WinEnsTest'; Property = 'Value'; Kind = 'DWord'; CreatedKeys = @() }
        Invoke-RegistryPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $registryMeta -Backup @{ P = $entry } -Action 'RestorePending'
        $registryMeta.RestorePending | Should -Be $Expected
      }

      It 'Registry: does not plan a write to a registry value that is not the one of the backup' {
        $entry = @{ WinEnsBackupEntry = 3; Value = 0; Exists = $true; Path = 'HKLM:\SOFTWARE\WinEnsOld'; Property = 'Value'; Kind = 'DWord'; CreatedKeys = @() }
        Invoke-RegistryPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $registryMeta -Backup @{ P = $entry } -Action 'RestorePending'
        $registryMeta.RestorePending | Should -BeFalse
        $registryMeta.RestoreUnavailable | Should -BeTrue
        @($script:Info.ManualActions | Where-Object { $_.Reason -match 'ha cambiado desde la copia' }).Count | Should -Be 1
      }

      It 'Security: is pending only when the stored value differs (<Case>)' -ForEach @(
        @{ Case = 'same value'; Saved = 12; Expected = $false }
        @{ Case = 'other value'; Saved = 8; Expected = $true }
      ) {
        $entry = @{ WinEnsBackupEntry = 3; Value = $Saved; Exists = $true; Area = 'System Access'; Property = 'MinimumPasswordLength'; Raw = $null }
        Invoke-SecurityPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $securityMeta -Backup @{ P = $entry } -Action 'RestorePending'
        $securityMeta.RestorePending | Should -Be $Expected
      }

      It 'Security: does not plan a write to a setting that is not the one of the backup' {
        $entry = @{ WinEnsBackupEntry = 3; Value = 8; Exists = $true; Area = 'System Access'; Property = 'PasswordHistorySize'; Raw = $null }
        Invoke-SecurityPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $securityMeta -Backup @{ P = $entry } -Action 'RestorePending'
        $securityMeta.RestorePending | Should -BeFalse
        $securityMeta.RestoreUnavailable | Should -BeTrue
        @($script:Info.ManualActions | Where-Object { $_.Reason -match 'ha cambiado desde la copia' }).Count | Should -Be 1
      }

      It 'Service: is not pending when the stored start type is the current one' {
        $entry = @{ WinEnsBackupEntry = 3; Value = 'Disabled'; Exists = $true; ServiceName = 'WinEnsTest'; StartType = 'Disabled'; Delayed = $false }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $serviceMeta -Backup @{ P = $entry } -Action 'RestorePending'
        $serviceMeta.RestorePending | Should -BeFalse
      }

      It 'Service: does not plan a change of a service that is not the one of the backup' {
        $entry = @{ WinEnsBackupEntry = 3; Value = 'Manual'; Exists = $true; ServiceName = 'WinEnsOld'; StartType = 'Manual'; Delayed = $false }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $serviceMeta -Backup @{ P = $entry } -Action 'RestorePending'
        $serviceMeta.RestorePending | Should -BeFalse
        $serviceMeta.RestoreUnavailable | Should -BeTrue
        @($script:Info.ManualActions | Where-Object { $_.Reason -match 'ha cambiado desde la copia' }).Count | Should -Be 1
      }
    }

    Context 'Custom' {
      BeforeEach {
        $meta = [PSCustomObject]@{ Name = 'P'; Type = 'Custom'; Initialized = $true }
        function Initialize-Policy { }
        function Test-Policy { }
        function Backup-Policy { }
        function Set-Policy { }
        function Restore-Policy { $Script:Restored = $true }
        function Assert-Policy { $Script:AssertResult }
        $Script:Restored = $false
      }

      It 'is pending when Assert-Policy reports that the policy does not have the value of the backup' {
        $Script:AssertResult = $false
        Invoke-CustomPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ P = 1 } -Action 'RestorePending'
        $meta.RestorePending | Should -BeTrue
        $Script:Restored | Should -BeFalse
      }

      It 'is not pending when Assert-Policy accepts the current state' {
        $Script:AssertResult = $true
        Invoke-CustomPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ P = 1 } -Action 'RestorePending'
        $meta.RestorePending | Should -BeFalse
        $meta.RestoreUnavailable | Should -BeFalse
        @($script:Info.ManualActions).Count | Should -Be 0
      }

      It 'reports a value that cannot be restored when Assert-Policy marks it' {
        function Assert-Policy { $PolicyMeta | Add-Member -NotePropertyName RestoreUnavailable -NotePropertyValue $true -Force; $true }
        Invoke-CustomPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ P = 1 } -Action 'RestorePending'
        $meta.RestorePending | Should -BeFalse
        $meta.RestoreUnavailable | Should -BeTrue
        @($script:Info.ManualActions | Where-Object { $_.Policy -eq 'P' }).Count | Should -Be 1
      }

      It 'does not report as restored a policy whose accounts or profiles were reported as manual actions' {
        function Assert-Policy { Add-ManualAction -GroupName 'G' -PolicyName 'P' -Reason 'La cuenta ya no existe.'; $true }
        Invoke-CustomPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ P = 1 } -Action 'RestorePending'
        $meta.RestorePending | Should -BeFalse
        $meta.RestoreUnavailable | Should -BeTrue
        @($script:Info.ManualActions).Count | Should -Be 1
        $script:Info.ManualActions[0].Reason | Should -Be 'La cuenta ya no existe.'
      }
    }
  }
}
