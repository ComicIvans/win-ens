###############################################################################
# UserRegistry.Tests.ps1
# Pester 5+ tests for registry policies under HKCU, which are applied to every
# user profile and to the Default profile. Hives are simulated in memory.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery {
  . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
  Import-WinEnsForTest
}

InModuleScope WinEns {
  BeforeAll {
    Reset-WinEnsState

    # Stand-ins for the module functions that write to the console, the backup file or the run JSON
    Mock Show-TableRow { }
    Mock Show-Warning { }
    Mock Show-Info { }
    Mock Show-Success { }
    Mock Save-Backup { }
    Mock Add-ManualAction { $Script:ManualActions.Add("$PolicyName|$Reason") }
    Mock Exit-WithError { $Script:Errors.Add($Message) }

    $script:Config = [PSCustomObject]@{ EnforceMinimumPolicyValues = $false }
    $Script:CurrentSid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value

    function New-TestPolicyMeta {
      [PSCustomObject]@{
        Name             = 'Screensaver_PasswordProtect'
        Description      = 'Proteger el protector de pantalla mediante contraseña'
        Type             = 'Registry'
        Path             = 'HKCU:\Software\Policies\Microsoft\Windows\Control Panel\Desktop'
        Property         = 'ScreenSaverIsSecure'
        ExpectedValue    = 1
        ValueKind        = 'String'
        ComparisonMethod = 'AllowedValues'
        AllowedValues    = @('1')
        CurrentValue     = $null
        IsValid          = $null
        Initialized      = $false
      }
    }
  }

  AfterAll {
    Reset-WinEnsState
  }

  Describe 'ConvertFrom-UserRegistryBackup' {
    It 'reads a per-user backup loaded from JSON' {
      $value = ConvertTo-HashtableRecursive ('{ "Format": "PerUser", "Profiles": { "S-1-5-21-1-2-3-1001": "1", "Default": null } }' | ConvertFrom-Json)
      $map = ConvertFrom-UserRegistryBackup -Value $value -ValueKind String
      @($map.Keys | Sort-Object) | Should -Be @('Default', 'S-1-5-21-1-2-3-1001')
      $map['Default'] | Should -BeNullOrEmpty
    }

    It 'reads a per-user backup taken in the same execution' {
      $value = [PSCustomObject]@{ Format = 'PerUser'; Profiles = [PSCustomObject]@{ 'S-1-5-21-1-2-3-1001' = '0' } }
      (ConvertFrom-UserRegistryBackup -Value $value -ValueKind String)['S-1-5-21-1-2-3-1001'] | Should -Be '0'
    }

    It 'restores a backup in the previous format (a single value) only to the current user' {
      $map = ConvertFrom-UserRegistryBackup -Value '0' -ValueKind String
      @($map.Keys) | Should -Be @($Script:CurrentSid)
      $map[$Script:CurrentSid] | Should -Be '0'
    }

    It 'rejects profile ids that are not user SIDs: <_>' -ForEach @('..\x', 'S-1-5-18', "S-1-5-21-1-2-3-1001`n", 'WINENS_x') {
      $value = @{ Format = 'PerUser'; Profiles = @{ $_ = '1' } }
      { ConvertFrom-UserRegistryBackup -Value $value -ValueKind String } | Should -Throw
    }

    It 'rejects values of the wrong type' {
      $value = @{ Format = 'PerUser'; Profiles = @{ 'S-1-5-21-1-2-3-1001' = @{ nested = 1 } } }
      { ConvertFrom-UserRegistryBackup -Value $value -ValueKind String } | Should -Throw
    }

    It 'reads a backup entry of format 3 loaded from JSON, with the kind and the created keys of each profile' {
      $json = '{ "WinEnsBackupEntry": 3, "Format": "PerUser", "Path": "HKCU:\\Software\\Policies\\X", "Property": "P", "Profiles": {' +
      ' "S-1-5-21-1-2-3-1001": { "Value": 1, "Exists": true, "Kind": "DWord", "CreatedKeys": [] },' +
      ' "Default": { "Value": null, "Exists": false, "Kind": "String", "CreatedKeys": ["HKCU:\\Software\\Policies\\X"] } } }'
      $value = ConvertTo-HashtableRecursive ($json | ConvertFrom-Json)
      $values = ConvertFrom-UserRegistryBackup -Value $value -ValueKind String
      $values['S-1-5-21-1-2-3-1001'] | Should -Be 1
      $values['Default'] | Should -BeNullOrEmpty
      $detailed = ConvertFrom-UserRegistryBackup -Value $value -ValueKind String -Detailed
      $detailed['S-1-5-21-1-2-3-1001'].Kind | Should -Be 'DWord'
      $detailed['Default'].Exists | Should -BeFalse
      $detailed['Default'].CreatedKeys | Should -Be @('HKCU:\Software\Policies\X')
    }

    It 'gives the older formats the kind of the policy and no created keys' {
      $detailed = ConvertFrom-UserRegistryBackup -Value @{ Format = 'PerUser'; Profiles = @{ 'S-1-5-21-1-2-3-1001' = '0' } } -ValueKind String -Detailed
      $detailed['S-1-5-21-1-2-3-1001'].Kind | Should -Be 'String'
      $detailed['S-1-5-21-1-2-3-1001'].Exists | Should -BeTrue
      @($detailed['S-1-5-21-1-2-3-1001'].CreatedKeys).Count | Should -Be 0
    }
  }

  Describe 'Test-RegistryPolicyCompliance' {
    It 'matches the comparison of machine-wide registry policies' {
      $meta = New-TestPolicyMeta
      Test-RegistryPolicyCompliance -PolicyMeta $meta -Value '1' | Should -BeTrue
      Test-RegistryPolicyCompliance -PolicyMeta $meta -Value '0' | Should -BeFalse
      Test-RegistryPolicyCompliance -PolicyMeta $meta -Value $null | Should -BeFalse
    }

    It 'throws for an unsupported comparison method' {
      $meta = New-TestPolicyMeta
      $meta.ComparisonMethod = 'Whatever'
      { Test-RegistryPolicyCompliance -PolicyMeta $meta -Value '1' } | Should -Throw
    }
  }

  Describe 'Invoke-UserRegistryPolicy' {
    BeforeEach {
      $Script:ManualActions = New-Object System.Collections.Generic.List[string]
      $Script:Errors = New-Object System.Collections.Generic.List[string]
      $Script:Hives = @{ 'S-1-5-21-1-2-3-1001' = @{}; 'S-1-5-21-1-2-3-1002' = @{ ScreenSaverIsSecure = '1' }; 'Default' = @{} }
      $Script:Hives[$Script:CurrentSid] = @{}
      $Script:Unloadable = @()
      $Script:Writes = New-Object System.Collections.Generic.List[string]
      $script:Info = [PSCustomObject]@{ Action = 'Set' }

      Mock Get-UserRegistryTarget {
        , @($Script:Hives.Keys | Sort-Object | ForEach-Object { [PSCustomObject]@{ Id = $_; Label = $_; Loaded = $false; HivePath = "C:\Users\$_\NTUSER.DAT" } })
      }
      Mock Invoke-WithUserHive {
        if ($Target.Id -in $Script:Unloadable) { throw "No se ha podido cargar el registro de '$($Target.Id)'" }
        & $ScriptBlock $Target.Id
      }
      Mock Get-UserRegistryValue { [PSCustomObject]@{ Value = $Script:Hives[$Root][$Property] } }
      Mock Set-UserRegistryValue {
        $Script:Writes.Add("$Root=$Value")
        if ($null -eq $Value) { $Script:Hives[$Root].Remove($Property) } else { $Script:Hives[$Root][$Property] = "$Value" }
      }

      $meta = New-TestPolicyMeta
      $info = [PSCustomObject]@{ Name = $meta.Name }
      $invoke = { param($Action, $Backup) Invoke-RegistryPolicy -GroupName 'MP_EQ_2' -PolicyInfo $info -PolicyMeta $meta -Backup $Backup -Action $Action }
    }

    It 'reads every profile and the Default profile, and does not comply if any of them does not' {
      & $invoke 'Initialize' @{}
      $meta.UserValues.Count | Should -Be 4
      $meta.IsValid | Should -BeFalse
    }

    It 'complies only when every profile complies' {
      foreach ($id in @($Script:Hives.Keys)) { $Script:Hives[$id]['ScreenSaverIsSecure'] = '1' }
      & $invoke 'Initialize' @{}
      $meta.IsValid | Should -BeTrue
      $meta.CurrentValue | Should -Be '1'
    }

    It 'counts a profile whose hive cannot be loaded as not compliant' {
      foreach ($id in @($Script:Hives.Keys)) { $Script:Hives[$id]['ScreenSaverIsSecure'] = '1' }
      $Script:Unloadable = @('S-1-5-21-1-2-3-1001')
      & $invoke 'Initialize' @{}
      $meta.IsValid | Should -BeFalse
    }

    It 'backs up each profile, applies the value only where needed and restores each profile' {
      $backup = [ordered]@{}
      & $invoke 'Initialize' $backup
      & $invoke 'Backup' $backup
      $backup[$meta.Name].Format | Should -Be 'PerUser'
      & $invoke 'Set' $backup
      $Script:Writes | Should -Not -Contain 'S-1-5-21-1-2-3-1002=1'
      $Script:Writes.Count | Should -Be 3
      $script:Info.Action = 'Set'
      & $invoke 'Assert' $backup
      $meta.IsValid | Should -BeTrue

      # Restore from the JSON file, as a later execution would
      $loaded = ConvertTo-HashtableRecursive ($backup | ConvertTo-Json -Depth 5 | ConvertFrom-Json)
      $script:Info.Action = 'Restore'
      $Script:Writes.Clear()
      & $invoke 'Initialize' $loaded
      & $invoke 'Restore' $loaded
      $Script:Writes.Count | Should -Be 3
      $Script:Hives['S-1-5-21-1-2-3-1001'].ContainsKey('ScreenSaverIsSecure') | Should -BeFalse
      $Script:Hives['S-1-5-21-1-2-3-1002']['ScreenSaverIsSecure'] | Should -Be '1'
      $Script:Errors | Should -BeNullOrEmpty
    }

    It 'plans the restore only when a profile differs from the backup, without changing anything' {
      $backup = [ordered]@{}
      & $invoke 'Initialize' $backup
      & $invoke 'Backup' $backup
      $loaded = ConvertTo-HashtableRecursive ($backup | ConvertTo-Json -Depth 5 | ConvertFrom-Json)
      $script:Info.Action = 'Restore'
      & $invoke 'Initialize' $loaded
      & $invoke 'RestorePending' $loaded
      $meta.RestorePending | Should -BeFalse
      $Script:Hives['S-1-5-21-1-2-3-1001']['ScreenSaverIsSecure'] = '1'
      & $invoke 'Initialize' $loaded
      & $invoke 'RestorePending' $loaded
      $meta.RestorePending | Should -BeTrue
      $Script:Writes | Should -BeNullOrEmpty
    }

    It 'only changes profiles saved in the backup' {
      $backup = @{ $meta.Name = [PSCustomObject]@{ Format = 'PerUser'; Profiles = [PSCustomObject]@{ 'S-1-5-21-1-2-3-1001' = $null } } }
      & $invoke 'Initialize' $backup
      & $invoke 'Set' $backup
      $Script:Writes | Should -Be @('S-1-5-21-1-2-3-1001=1')
    }

    It 'restores a backup in the previous format only to the current user' {
      foreach ($id in @($Script:Hives.Keys)) { $Script:Hives[$id]['ScreenSaverIsSecure'] = '1' }
      $script:Info.Action = 'Restore'
      $backup = @{ $meta.Name = '0' }
      & $invoke 'Initialize' $backup
      & $invoke 'Restore' $backup
      $Script:Writes | Should -Be @("$($Script:CurrentSid)=0")
    }

    It 'reports a hive that cannot be loaded as a manual action instead of retrying forever' {
      $backup = [ordered]@{}
      & $invoke 'Initialize' $backup
      & $invoke 'Backup' $backup
      & $invoke 'Set' $backup
      $Script:Unloadable = @('S-1-5-21-1-2-3-1001')
      $script:AnyPolicyNotValidated = $false
      & $invoke 'Assert' $backup
      $script:AnyPolicyNotValidated | Should -BeFalse
      $Script:ManualActions.Count | Should -Be 1
    }

    It 'reports an error instead of success when the backup of the policy is not valid' {
      $backup = @{ $meta.Name = [PSCustomObject]@{ Format = 'PerUser'; Profiles = [PSCustomObject]@{ 'S-1-5-21-1-2-3-1001' = [byte[]](1, 2) } } }
      & $invoke 'Initialize' $backup
      & $invoke 'Set' $backup
      $Script:Writes | Should -BeNullOrEmpty
      $Script:Errors.Count | Should -Be 1
      $Script:Errors[0] | Should -Match 'no es válida'
    }

    It 'reports the profiles that were not in the backup as a manual action when they still do not comply' {
      $backup = @{ $meta.Name = [PSCustomObject]@{ Format = 'PerUser'; Profiles = [PSCustomObject]@{ 'S-1-5-21-1-2-3-1001' = $null } } }
      & $invoke 'Initialize' $backup
      & $invoke 'Set' $backup
      $script:AnyPolicyNotValidated = $false
      & $invoke 'Assert' $backup
      $script:AnyPolicyNotValidated | Should -BeFalse
      $Script:ManualActions.Count | Should -Be 1
      $Script:ManualActions[0] | Should -Match 'no figuraban en la copia'
      $Script:ManualActions[0] | Should -Match 'Default'
    }
    It 'restores the other profiles and reports the ones that cannot be loaded or no longer exist, without retrying' {
      foreach ($id in @($Script:Hives.Keys)) { $Script:Hives[$id]['ScreenSaverIsSecure'] = '1' }
      $backup = ConvertTo-HashtableRecursive (@{ $meta.Name = @{ Format = 'PerUser'; Profiles = @{ 'S-1-5-21-1-2-3-1001' = '0'; 'S-1-5-21-1-2-3-1002' = '0'; 'S-1-5-21-1-2-3-9999' = '0' } } } | ConvertTo-Json -Depth 5 | ConvertFrom-Json)
      $Script:Unloadable = @('S-1-5-21-1-2-3-1001')
      $script:Info.Action = 'Restore'
      & $invoke 'Initialize' $backup
      & $invoke 'Restore' $backup
      $Script:Writes | Should -Be @('S-1-5-21-1-2-3-1002=0')
      $Script:Errors | Should -BeNullOrEmpty
      $Script:ManualActions.Count | Should -Be 1
      $Script:ManualActions[0] | Should -Match '9999'
      $Script:ManualActions[0] | Should -Match '1001'

      $script:AnyPolicyNotValidated = $false
      & $invoke 'Assert' $backup
      $script:AnyPolicyNotValidated | Should -BeFalse
    }
  }
}
