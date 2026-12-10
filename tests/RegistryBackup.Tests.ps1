###############################################################################
# RegistryBackup.Tests.ps1
# Pester 5+ tests for the backup entries (format 3) of registry policies: the
# value, whether it existed, its kind and the keys that applying the policy
# creates are saved, written to JSON and restored, for HKLM and for every user
# profile (HKCU). Also the checks of the value kind, the definition of the
# policy and the retries of Assert while restoring.
# The registry is simulated in memory: nothing is read from or changed on the
# computer.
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
    Mock Show-TableRow { $Script:TestRows.Add($CurrentValue) }
    Mock Show-Info { }
    Mock Show-Success { }
    Mock Show-Warning { $Script:TestWarnings.Add($Message) }
    Mock Save-Backup { }
    Mock Save-GlobalInfo { }
    Mock Exit-WithError { $Script:TestErrors.Add($Message) }

    $script:Config = [PSCustomObject]@{ EnforceMinimumPolicyValues = $false }

    # Reads a backup as a later execution reads the backup file
    function ConvertTo-TestLoadedBackup {
      param([System.Collections.IDictionary]$Backup)
      ConvertTo-HashtableRecursive ($Backup | ConvertTo-Json -Depth 10 | ConvertFrom-Json)
    }
  }

  AfterAll {
    Reset-WinEnsState
  }

  Describe 'Machine registry policies (HKLM)' {
    BeforeAll {
      $key = 'HKLM:\SOFTWARE\WinEnsTest|Value'

      function New-TestRegistryMeta {
        param([string]$Kind, [object]$Expected, [string]$Method = 'AllowedValues')
        $meta = [PSCustomObject]@{
          Name             = 'P'
          Description      = 'Política de prueba'
          Type             = 'Registry'
          Path             = 'HKLM:\SOFTWARE\WinEnsTest'
          Property         = 'Value'
          ExpectedValue    = $Expected
          ValueKind        = $Kind
          ComparisonMethod = $Method
          CurrentValue     = $null
          IsValid          = $null
          Initialized      = $false
        }
        if ($Method -eq 'AllowedValues') { $meta | Add-Member -NotePropertyName AllowedValues -NotePropertyValue @($Expected) }
        return $meta
      }
    }

    BeforeEach {
      # 'path|property' -> @{ Value; Kind }
      $Script:TestRegistry = @{}
      $Script:TestMissingKeys = @()
      $Script:TestWrites = New-Object System.Collections.Generic.List[object]
      $Script:TestWarnings = New-Object System.Collections.Generic.List[string]
      $Script:TestErrors = New-Object System.Collections.Generic.List[string]
      $Script:TestRows = New-Object System.Collections.Generic.List[object]
      $script:Info = [PSCustomObject]@{ Action = 'Set'; AppliedChanges = 0; ManualActions = @() }
      $script:AnyPolicyNotValidated = $false

      Mock Get-RegistryValueInfo {
        $stored = $Script:TestRegistry["$Path|$Property"]
        if ($null -eq $stored) { return [PSCustomObject]@{ Exists = $false; Value = $null; Kind = $null; MissingKeys = $Script:TestMissingKeys } }
        return [PSCustomObject]@{ Exists = $true; Value = $stored.Value; Kind = $stored.Kind; MissingKeys = @() }
      }
      Mock Set-RegistryPolicyValue {
        $Script:TestWrites.Add([PSCustomObject]@{ Value = $Value; Kind = $ValueKind; RemoveKeys = @($RemoveKeys | Where-Object { $_ }) })
        if ($null -eq $Value) { $Script:TestRegistry.Remove("$Path|$Property") }
        else { $Script:TestRegistry["$Path|$Property"] = @{ Value = $Value; Kind = $ValueKind } }
      }

      $info = [PSCustomObject]@{ Name = 'P' }
      $invoke = { param($Meta, $Action, $Backup) Invoke-RegistryPolicy -GroupName 'G' -PolicyInfo $info -PolicyMeta $Meta -Backup $Backup -Action $Action }
    }

    It 'saves, applies and restores a <Case> value with its kind' -ForEach @(
      @{ Case = 'DWord'; Kind = 'DWord'; Method = 'AllowedValues'; Expected = 1; Original = 0; OriginalKind = 'DWord' }
      @{ Case = 'DWord above 2 GiB'; Kind = 'DWord'; Method = 'AllowedValues'; Expected = 1; Original = [long]4294901760; OriginalKind = 'DWord' }
      @{ Case = 'QWord'; Kind = 'QWord'; Method = 'AllowedValues'; Expected = 1; Original = [long]5000000000; OriginalKind = 'QWord' }
      @{ Case = 'String'; Kind = 'String'; Method = 'AllowedValues'; Expected = '1'; Original = '0'; OriginalKind = 'String' }
      @{ Case = 'ExpandString'; Kind = 'ExpandString'; Method = 'AllowedValues'; Expected = '%SystemRoot%\b'; Original = '%SystemRoot%\a'; OriginalKind = 'ExpandString' }
      @{ Case = 'MultiString with several elements'; Kind = 'MultiString'; Method = 'ExactSet'; Expected = @('a', 'b'); Original = [string[]]@('c', 'd'); OriginalKind = 'MultiString' }
      @{ Case = 'MultiString with one element that contains a comma'; Kind = 'MultiString'; Method = 'ExactSet'; Expected = @('a'); Original = [string[]]@('x,y'); OriginalKind = 'MultiString' }
      @{ Case = 'empty MultiString'; Kind = 'MultiString'; Method = 'ExactSet'; Expected = @('a'); Original = [string[]]@(); OriginalKind = 'MultiString' }
      @{ Case = 'DWord where the policy expects a String'; Kind = 'String'; Method = 'AllowedValues'; Expected = '1'; Original = 1; OriginalKind = 'DWord' }
    ) {
      $Script:TestRegistry[$key] = @{ Value = $Original; Kind = $OriginalKind }
      $meta = New-TestRegistryMeta -Kind $Kind -Expected $Expected -Method $Method
      $backup = [ordered]@{}

      & $invoke $meta 'Initialize' $backup
      $meta.IsValid | Should -BeFalse
      & $invoke $meta 'Backup' $backup
      $backup['P'].WinEnsBackupEntry | Should -Be 3
      $backup['P'].Exists | Should -BeTrue
      $backup['P'].Kind | Should -Be $OriginalKind
      & $invoke $meta 'Set' $backup
      $Script:TestRegistry[$key].Kind | Should -Be $Kind
      & $invoke $meta 'Assert' $backup
      $meta.IsValid | Should -BeTrue
      $script:AnyPolicyNotValidated | Should -BeFalse

      # A later execution restores the backup read from its JSON file
      $loaded = ConvertTo-TestLoadedBackup $backup
      $script:Info.Action = 'Restore'
      & $invoke $meta 'Initialize' $loaded
      & $invoke $meta 'RestorePending' $loaded
      $meta.RestorePending | Should -BeTrue
      & $invoke $meta 'Restore' $loaded
      $Script:TestRegistry[$key].Kind | Should -Be $OriginalKind
      Test-PolicyValueEqual -Current $Script:TestRegistry[$key].Value -Expected $Original | Should -BeTrue
      @($Script:TestRegistry[$key].Value).Count | Should -Be @($Original).Count

      & $invoke $meta 'Initialize' $loaded
      & $invoke $meta 'RestorePending' $loaded
      $meta.RestorePending | Should -BeFalse
      & $invoke $meta 'Assert' $loaded
      $script:AnyPolicyNotValidated | Should -BeFalse
      $Script:TestErrors | Should -BeNullOrEmpty
    }

    It 'removes the value and the keys that applying the profile created' {
      $Script:TestMissingKeys = @('HKLM:\SOFTWARE\WinEnsTest')
      $meta = New-TestRegistryMeta -Kind 'DWord' -Expected 1
      $backup = [ordered]@{}
      & $invoke $meta 'Initialize' $backup
      & $invoke $meta 'Backup' $backup
      $backup['P'].Exists | Should -BeFalse
      $backup['P'].CreatedKeys | Should -Be @('HKLM:\SOFTWARE\WinEnsTest')
      & $invoke $meta 'Set' $backup

      $loaded = ConvertTo-TestLoadedBackup $backup
      $script:Info.Action = 'Restore'
      & $invoke $meta 'Initialize' $loaded
      & $invoke $meta 'Restore' $loaded
      $Script:TestRegistry.ContainsKey($key) | Should -BeFalse
      $last = $Script:TestWrites[$Script:TestWrites.Count - 1]
      $last.Value | Should -BeNullOrEmpty
      $last.RemoveKeys | Should -Be @('HKLM:\SOFTWARE\WinEnsTest')
    }

    It 'restores backups of 2.0.0 (<Case>)' -ForEach @(
      @{ Case = 'a value'; Saved = 0; ExpectedExists = $true }
      @{ Case = 'a value that did not exist'; Saved = $null; ExpectedExists = $false }
    ) {
      $Script:TestRegistry[$key] = @{ Value = 1; Kind = 'DWord' }
      $meta = New-TestRegistryMeta -Kind 'DWord' -Expected 1
      $script:Info.Action = 'Restore'
      $backup = @{ P = $Saved }
      & $invoke $meta 'Initialize' $backup
      & $invoke $meta 'RestorePending' $backup
      $meta.RestorePending | Should -BeTrue
      & $invoke $meta 'Restore' $backup
      $Script:TestRegistry.ContainsKey($key) | Should -Be $ExpectedExists
      if ($ExpectedExists) { $Script:TestRegistry[$key].Value | Should -Be $Saved }
      $Script:TestErrors | Should -BeNullOrEmpty
    }

    It 'restores a REG_SZ of a 2.0.0 backup with the kind that the policy declares now' {
      # 2.0.0 declared ScRemoveOption as DWord and wrote a REG_DWORD; the backup holds the original text
      $Script:TestRegistry[$key] = @{ Value = 1; Kind = 'DWord' }
      $meta = New-TestRegistryMeta -Kind 'String' -Expected '1'
      $script:Info.Action = 'Restore'
      $backup = @{ P = '0' }
      & $invoke $meta 'Initialize' $backup
      & $invoke $meta 'Restore' $backup
      $Script:TestRegistry[$key].Kind | Should -Be 'String'
      $Script:TestRegistry[$key].Value | Should -Be '0'
    }

    It 'does not restore a backup taken for another registry value' {
      $Script:TestRegistry[$key] = @{ Value = 1; Kind = 'DWord' }
      $meta = New-TestRegistryMeta -Kind 'DWord' -Expected 1
      $script:Info.Action = 'Restore'
      $backup = @{ P = @{ WinEnsBackupEntry = 3; Path = 'HKLM:\SOFTWARE\Other'; Property = 'Value'; Exists = $true; Value = 0; Kind = 'DWord'; CreatedKeys = @() } }
      & $invoke $meta 'Initialize' $backup
      & $invoke $meta 'RestorePending' $backup
      $meta.RestorePending | Should -BeFalse
      $meta.RestoreUnavailable | Should -BeTrue
      @($script:Info.ManualActions).Count | Should -Be 1
      $script:Info.ManualActions[0].Reason | Should -Match 'La definición de la política ha cambiado desde la copia'

      & $invoke $meta 'Restore' $backup
      & $invoke $meta 'Assert' $backup
      $Script:TestWrites | Should -BeNullOrEmpty
      $script:AnyPolicyNotValidated | Should -BeFalse
    }

    It 'accepts the same path spelled with repeated backslashes or in another case' {
      $meta = New-TestRegistryMeta -Kind 'DWord' -Expected 1
      $entry = @{ WinEnsBackupEntry = 3; Path = 'hklm:\\software\\WinEnsTest\'; Property = 'value'; Exists = $true; Value = 0; Kind = 'DWord'; CreatedKeys = @() }
      Test-RegistryBackupDefinition -Entry $entry -PolicyMeta $meta | Should -BeTrue
    }

    It 'rejects a backup entry that is not valid (<Case>)' -ForEach @(
      @{ Case = 'a created key outside the policy path'; Entry = @{ Exists = $false; Value = $null; Kind = 'DWord'; CreatedKeys = @('HKLM:\SOFTWARE\Other') } }
      @{ Case = 'a created key that climbs the path'; Entry = @{ Exists = $false; Value = $null; Kind = 'DWord'; CreatedKeys = @('HKLM:\SOFTWARE\WinEnsTest\..\..\SYSTEM') } }
      @{ Case = 'a root key'; Entry = @{ Exists = $false; Value = $null; Kind = 'DWord'; CreatedKeys = @('HKLM:\') } }
      @{ Case = 'an unknown kind'; Entry = @{ Exists = $true; Value = 1; Kind = 'Bogus'; CreatedKeys = @() } }
      @{ Case = 'a value of the wrong kind'; Entry = @{ Exists = $true; Value = 'abc'; Kind = 'DWord'; CreatedKeys = @() } }
      @{ Case = 'an existing value without data'; Entry = @{ Exists = $true; Value = $null; Kind = 'DWord'; CreatedKeys = @() } }
      @{ Case = 'a missing value with data'; Entry = @{ Exists = $false; Value = 1; Kind = 'DWord'; CreatedKeys = @() } }
      @{ Case = 'Exists that is not a boolean'; Entry = @{ Exists = 'yes'; Value = 1; Kind = 'DWord'; CreatedKeys = @() } }
      @{ Case = 'no path'; Entry = @{ Path = ''; Exists = $true; Value = 1; Kind = 'DWord'; CreatedKeys = @() } }
    ) {
      $meta = New-TestRegistryMeta -Kind 'DWord' -Expected 1
      $value = @{ WinEnsBackupEntry = 3; Path = 'HKLM:\SOFTWARE\WinEnsTest'; Property = 'Value' }
      foreach ($name in $Entry.Keys) { $value[$name] = $Entry[$name] }
      { ConvertFrom-RegistryBackupEntry -Entry $value -PolicyMeta $meta } | Should -Throw
    }

    It 'reports an entry that is not valid as an error of the restore, without writing' {
      $Script:TestRegistry[$key] = @{ Value = 1; Kind = 'DWord' }
      $meta = New-TestRegistryMeta -Kind 'DWord' -Expected 1
      $script:Info.Action = 'Restore'
      $backup = @{ P = @{ WinEnsBackupEntry = 3; Path = 'HKLM:\SOFTWARE\WinEnsTest'; Property = 'Value'; Exists = $true; Value = 'abc'; Kind = 'DWord'; CreatedKeys = @() } }
      & $invoke $meta 'Initialize' $backup
      & $invoke $meta 'RestorePending' $backup
      $meta.RestorePending | Should -BeTrue
      & $invoke $meta 'Restore' $backup
      $Script:TestErrors.Count | Should -Be 1
      $Script:TestWrites | Should -BeNullOrEmpty
    }

    It 'retries the restore while the value keeps the applied value' {
      # The write has no effect, as if something reverted it: Assert must flag the policy and restore it again
      Mock Set-RegistryPolicyValue { $Script:TestWrites.Add([PSCustomObject]@{ Value = $Value; Kind = $ValueKind; RemoveKeys = @() }) }
      $Script:TestRegistry[$key] = @{ Value = 1; Kind = 'DWord' }
      $meta = New-TestRegistryMeta -Kind 'DWord' -Expected 1
      $script:Info.Action = 'Restore'
      $backup = @{ P = @{ WinEnsBackupEntry = 3; Path = 'HKLM:\SOFTWARE\WinEnsTest'; Property = 'Value'; Exists = $true; Value = 0; Kind = 'DWord'; CreatedKeys = @() } }
      & $invoke $meta 'Initialize' $backup
      & $invoke $meta 'Restore' $backup
      $Script:TestWrites.Count | Should -Be 1
      & $invoke $meta 'Assert' $backup
      $script:AnyPolicyNotValidated | Should -BeTrue
      $Script:TestWrites.Count | Should -Be 2
      $Script:TestWrites[1].Value | Should -Be 0
    }

    It 'retries the restore of a value that only differs in its kind' {
      Mock Set-RegistryPolicyValue { $Script:TestWrites.Add([PSCustomObject]@{ Value = $Value; Kind = $ValueKind; RemoveKeys = @() }) }
      $Script:TestRegistry[$key] = @{ Value = '1'; Kind = 'String' }
      $meta = New-TestRegistryMeta -Kind 'String' -Expected '1'
      $script:Info.Action = 'Restore'
      $backup = @{ P = @{ WinEnsBackupEntry = 3; Path = 'HKLM:\SOFTWARE\WinEnsTest'; Property = 'Value'; Exists = $true; Value = 1; Kind = 'DWord'; CreatedKeys = @() } }
      & $invoke $meta 'Initialize' $backup
      & $invoke $meta 'Assert' $backup
      $script:AnyPolicyNotValidated | Should -BeTrue
      $Script:TestWrites[0].Kind | Should -Be 'DWord'
    }

    It 'does not comply when the value has another kind, shows it and rewrites it with the declared kind' {
      $Script:TestRegistry[$key] = @{ Value = 1; Kind = 'DWord' }
      $meta = New-TestRegistryMeta -Kind 'String' -Expected '1'
      & $invoke $meta 'Initialize' @{}
      $meta.IsValid | Should -BeFalse
      $meta.CurrentValueKind | Should -Be 'DWord'
      & $invoke $meta 'Test' @{}
      $Script:TestRows[0] | Should -Match 'REG_DWORD'
      $Script:TestRows[0] | Should -Match 'REG_SZ'
      & $invoke $meta 'Set' @{ P = 1 }
      $Script:TestRegistry[$key].Kind | Should -Be 'String'
      $Script:TestRegistry[$key].Value | Should -Be '1'
    }

    It 'accepts any text kind for the legal notice texts (NotEmpty)' {
      $Script:TestRegistry[$key] = @{ Value = [string[]]@('Aviso', 'legal'); Kind = 'MultiString' }
      $meta = New-TestRegistryMeta -Kind 'String' -Expected 'Aviso' -Method 'NotEmpty'
      & $invoke $meta 'Initialize' @{}
      $meta.IsValid | Should -BeTrue
    }

    It 'writes only the allowed elements of the current list for a Subset policy' {
      $Script:TestRegistry[$key] = @{ Value = [string[]]@('System\A', 'System\C'); Kind = 'MultiString' }
      $meta = New-TestRegistryMeta -Kind 'MultiString' -Expected @('System\A', 'Software\B') -Method 'Subset'
      & $invoke $meta 'Initialize' @{}
      $meta.IsValid | Should -BeFalse
      & $invoke $meta 'Set' @{ P = 1 }
      $written = $Script:TestRegistry[$key].Value
      @($written).Count | Should -Be 1
      $written[0] | Should -Be 'System\A'
    }

    Context 'Event log sizes' {
      BeforeEach {
        $logKey = 'HKLM:\SYSTEM\CurrentControlSet\Services\EventLog\Security|MaxSize'
        $policyKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\EventLog\Security|MaxSize'
        $meta = [PSCustomObject]@{
          Name = 'EventLog_Sec_MaxSize'; Description = 'Seguridad: Tamaño máximo del registro'; Type = 'Registry'
          Path = 'HKLM:\SYSTEM\CurrentControlSet\Services\EventLog\Security'; Property = 'MaxSize'; ExpectedValue = 167772160
          ValueKind = 'DWord'; ComparisonMethod = 'GreaterOrEqual'; MaximumValue = 4294901760; CurrentValue = $null; IsValid = $null; Initialized = $false
        }
      }

      It 'accepts a larger size, up to the maximum of an event log (<Size>: <Expected>)' -ForEach @(
        @{ Size = 167772160; Expected = $true }
        @{ Size = [long]4294901760; Expected = $true }
        @{ Size = 20971520; Expected = $false }
        @{ Size = [long]4294967295; Expected = $false }
      ) {
        $Script:TestRegistry[$logKey] = @{ Value = $Size; Kind = 'DWord' }
        & $invoke $meta 'Initialize' @{}
        $meta.IsValid | Should -Be $Expected
      }

      It 'warns when a group policy fixes a size that does not comply' {
        $Script:TestRegistry[$logKey] = @{ Value = 167772160; Kind = 'DWord' }
        $Script:TestRegistry[$policyKey] = @{ Value = 16384; Kind = 'DWord' }
        & $invoke $meta 'Initialize' @{}
        & $invoke $meta 'Test' @{}
        @($Script:TestWarnings | Where-Object { $_ -match 'directiva de grupo' -and $_ -match 'no cumple' }).Count | Should -Be 1
      }

      It 'says so when the size fixed by the group policy complies' {
        $Script:TestRegistry[$logKey] = @{ Value = 167772160; Kind = 'DWord' }
        $Script:TestRegistry[$policyKey] = @{ Value = 196608; Kind = 'DWord' }
        & $invoke $meta 'Initialize' @{}
        & $invoke $meta 'Test' @{}
        @($Script:TestWarnings | Where-Object { $_ -match 'directiva de grupo' -and $_ -match 'cumple con el perfil' -and $_ -notmatch 'no cumple' }).Count | Should -Be 1
      }

      It 'does not warn without a group policy' {
        $Script:TestRegistry[$logKey] = @{ Value = 167772160; Kind = 'DWord' }
        & $invoke $meta 'Initialize' @{}
        & $invoke $meta 'Test' @{}
        $Script:TestWarnings | Should -BeNullOrEmpty
      }
    }
  }

  Describe 'Per-user registry policies (HKCU)' {
    BeforeAll {
      $userKey = 'HKCU:\Software\Policies\WinEnsTest'
      function New-TestUserMeta {
        [PSCustomObject]@{
          Name             = 'P'
          Description      = 'Política de usuario de prueba'
          Type             = 'Registry'
          Path             = 'HKCU:\Software\Policies\WinEnsTest'
          Property         = 'ScreenSaverIsSecure'
          ExpectedValue    = '1'
          ValueKind        = 'String'
          ComparisonMethod = 'AllowedValues'
          AllowedValues    = @('1')
          CurrentValue     = $null
          IsValid          = $null
          Initialized      = $false
        }
      }
    }

    BeforeEach {
      # profile id -> @{ property -> @{ Value; Kind } }
      $Script:TestHives = [ordered]@{
        'Default'             = @{ ScreenSaverIsSecure = @{ Value = '1'; Kind = 'String' } }
        'S-1-5-21-1-2-3-1001' = @{}
        'S-1-5-21-1-2-3-1002' = @{ ScreenSaverIsSecure = @{ Value = 1; Kind = 'DWord' } }
      }
      $Script:TestUserMissing = @{ 'S-1-5-21-1-2-3-1001' = @($userKey) }
      $Script:TestWrites = New-Object System.Collections.Generic.List[object]
      $Script:TestWarnings = New-Object System.Collections.Generic.List[string]
      $Script:TestErrors = New-Object System.Collections.Generic.List[string]
      $Script:TestRows = New-Object System.Collections.Generic.List[object]
      $script:Info = [PSCustomObject]@{ Action = 'Set'; AppliedChanges = 0; ManualActions = @() }
      $script:AnyPolicyNotValidated = $false

      Mock Get-UserRegistryTarget {
        , @($Script:TestHives.Keys | ForEach-Object { [PSCustomObject]@{ Id = $_; Label = $_; Loaded = $false; HivePath = "C:\Users\$_\NTUSER.DAT" } })
      }
      Mock Invoke-WithUserHive { & $ScriptBlock $Target.Id }
      Mock Get-UserRegistryValue {
        $stored = $Script:TestHives[$Root][$Property]
        if ($null -eq $stored) {
          $missing = if ($Script:TestUserMissing.ContainsKey($Root)) { $Script:TestUserMissing[$Root] } else { @() }
          return [PSCustomObject]@{ Value = $null; Exists = $false; Kind = $null; MissingKeys = $missing }
        }
        return [PSCustomObject]@{ Value = $stored.Value; Exists = $true; Kind = $stored.Kind; MissingKeys = @() }
      }
      Mock Set-UserRegistryValue {
        $Script:TestWrites.Add([PSCustomObject]@{ Root = $Root; Value = $Value; Kind = $ValueKind; RemoveKeys = @($RemoveKeys | Where-Object { $_ }) })
        if ($null -eq $Value) { $Script:TestHives[$Root].Remove($Property) }
        else { $Script:TestHives[$Root][$Property] = @{ Value = $Value; Kind = $ValueKind } }
      }

      $meta = New-TestUserMeta
      $info = [PSCustomObject]@{ Name = 'P' }
      $invoke = { param($Action, $Backup) Invoke-RegistryPolicy -GroupName 'MP_EQ_2' -PolicyInfo $info -PolicyMeta $meta -Backup $Backup -Action $Action }
    }

    It 'saves each profile with its kind and created keys, and restores them' {
      $backup = [ordered]@{}
      & $invoke 'Initialize' $backup
      # 1001 has no value and 1002 has a REG_DWORD: neither complies
      $meta.IsValid | Should -BeFalse
      & $invoke 'Backup' $backup
      $entry = $backup['P']
      $entry.WinEnsBackupEntry | Should -Be 3
      $entry.Format | Should -Be 'PerUser'
      $entry.Path | Should -Be $userKey
      $entry.Profiles['S-1-5-21-1-2-3-1001'].Exists | Should -BeFalse
      $entry.Profiles['S-1-5-21-1-2-3-1001'].CreatedKeys | Should -Be @($userKey)
      $entry.Profiles['S-1-5-21-1-2-3-1002'].Kind | Should -Be 'DWord'
      $entry.Profiles['Default'].Kind | Should -Be 'String'

      & $invoke 'Set' $backup
      @($Script:TestWrites | ForEach-Object { $_.Root } | Sort-Object) | Should -Be @('S-1-5-21-1-2-3-1001', 'S-1-5-21-1-2-3-1002')
      @($Script:TestWrites | Where-Object { $_.Kind -ne 'String' }).Count | Should -Be 0
      & $invoke 'Assert' $backup
      $meta.IsValid | Should -BeTrue

      $loaded = ConvertTo-TestLoadedBackup $backup
      $script:Info.Action = 'Restore'
      $Script:TestWrites.Clear()
      & $invoke 'Initialize' $loaded
      & $invoke 'Restore' $loaded
      $Script:TestWrites.Count | Should -Be 2
      $removed = @($Script:TestWrites | Where-Object { $_.Root -eq 'S-1-5-21-1-2-3-1001' })[0]
      $removed.Value | Should -BeNullOrEmpty
      $removed.RemoveKeys | Should -Be @($userKey)
      $Script:TestHives['S-1-5-21-1-2-3-1002']['ScreenSaverIsSecure'].Kind | Should -Be 'DWord'
      $Script:TestHives['S-1-5-21-1-2-3-1002']['ScreenSaverIsSecure'].Value | Should -Be 1

      & $invoke 'Initialize' $loaded
      & $invoke 'RestorePending' $loaded
      $meta.RestorePending | Should -BeFalse
      $Script:TestErrors | Should -BeNullOrEmpty
    }

    It 'shows the kind of a profile whose value has another kind' {
      & $invoke 'Initialize' @{}
      @($meta.CurrentValue) -join ' ' | Should -Match 'REG_DWORD'
    }

    It 'does not restore a backup taken for another registry value' {
      $backup = @{ P = @{ WinEnsBackupEntry = 3; Format = 'PerUser'; Path = 'HKCU:\Software\Other'; Property = 'ScreenSaverIsSecure'
          Profiles = @{ 'S-1-5-21-1-2-3-1002' = @{ Value = '0'; Exists = $true; Kind = 'String'; CreatedKeys = @() } } } }
      $script:Info.Action = 'Restore'
      & $invoke 'Initialize' $backup
      & $invoke 'RestorePending' $backup
      $meta.RestoreUnavailable | Should -BeTrue
      $script:Info.ManualActions[0].Reason | Should -Match 'La definición de la política ha cambiado desde la copia'
      & $invoke 'Restore' $backup
      $Script:TestWrites | Should -BeNullOrEmpty
    }

    It 'rejects per-user entries that are not valid (<Case>)' -ForEach @(
      @{ Case = 'a created key outside the policy path'; ProfileEntry = @{ Value = $null; Exists = $false; Kind = 'String'; CreatedKeys = @('HKCU:\Software\Other') } }
      @{ Case = 'a value instead of an entry'; ProfileEntry = '1' }
      @{ Case = 'an unknown kind'; ProfileEntry = @{ Value = '1'; Exists = $true; Kind = 'Bogus'; CreatedKeys = @() } }
    ) {
      $value = @{ WinEnsBackupEntry = 3; Format = 'PerUser'; Path = 'HKCU:\Software\Policies\WinEnsTest'; Property = 'ScreenSaverIsSecure'; Profiles = @{ 'S-1-5-21-1-2-3-1001' = $ProfileEntry } }
      { ConvertFrom-UserRegistryBackup -Value $value -ValueKind String -Detailed } | Should -Throw
    }

    It 'retries the restore of a profile while its value keeps the applied value' {
      Mock Set-UserRegistryValue { $Script:TestWrites.Add([PSCustomObject]@{ Root = $Root; Value = $Value; Kind = $ValueKind; RemoveKeys = @() }) }
      $backup = @{ P = @{ WinEnsBackupEntry = 3; Format = 'PerUser'; Path = $userKey; Property = 'ScreenSaverIsSecure'
          Profiles = @{ 'Default' = @{ Value = '0'; Exists = $true; Kind = 'String'; CreatedKeys = @() } } } }
      $script:Info.Action = 'Restore'
      & $invoke 'Initialize' $backup
      & $invoke 'Restore' $backup
      $Script:TestWrites.Count | Should -Be 1
      & $invoke 'Assert' $backup
      $script:AnyPolicyNotValidated | Should -BeTrue
      $Script:TestWrites.Count | Should -Be 2
    }
  }
}
