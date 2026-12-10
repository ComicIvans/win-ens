###############################################################################
# SecurityPolicy.Tests.ps1
# Pester 5+ tests for the security policies (Policy.Security.ps1) and the secedit helpers (Secedit.ps1): user rights
# with untranslatable entries and tolerated SIDs, validation of restored values, backup entries of format 3, Assert
# after a restore, secedit warning codes and the locked temporary template.
# Every system access is mocked (secedit, the export, the account translation, the template writer).
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery {
  . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
  Import-WinEnsForTest
}

InModuleScope WinEns {
Describe 'Security policies' {
  BeforeAll {
    Reset-WinEnsState

    # Builds the metadata of a security policy as Invoke-Group leaves it after loading it
    function New-TestSecurityPolicy {
      param(
        [string]$Area = 'Privilege Rights',
        [string]$Property = 'SeTcbPrivilege',
        [AllowNull()]
        [AllowEmptyCollection()]
        [object]$ExpectedValue = @('*S-1-5-32-544'),
        [string]$ComparisonMethod = 'PrivilegeSet',
        [hashtable]$Extra = @{}
      )
      $meta = [PSCustomObject]@{
        Name             = 'TestPolicy'
        Description      = 'Política de prueba'
        Type             = 'Security'
        Area             = $Area
        Property         = $Property
        ExpectedValue    = $ExpectedValue
        ComparisonMethod = $ComparisonMethod
        Initialized      = $false
        IsValid          = $false
        CurrentValue     = $null
      }
      foreach ($key in $Extra.Keys) {
        $meta | Add-Member -NotePropertyName $key -NotePropertyValue $Extra[$key]
      }
      return $meta
    }

    # Runs one action of a security policy with the usual parameters
    function Invoke-TestSecurityAction {
      param(
        [PSCustomObject]$PolicyMeta,
        [System.Collections.IDictionary]$Backup = [ordered]@{},
        [string]$Action
      )
      Invoke-SecurityPolicy -GroupName 'TEST' -PolicyInfo ([PSCustomObject]@{ Name = $PolicyMeta.Name }) -PolicyMeta $PolicyMeta -Backup $Backup -Action $Action
    }
  }

  AfterAll {
    Reset-WinEnsState
  }

  BeforeEach {
    Reset-WinEnsState
    $script:Config = @{ RemoveUnknownPrivilegeSetEntries = $false; EnforceMinimumPolicyValues = $false; StopOnProfileError = $true }
    $script:Info = [PSCustomObject]@{ Action = 'Set'; ManualActions = @() }
    $script:WinEnsTestLines = @('[System Access]', 'LockoutBadCount = 3', '[Privilege Rights]', 'SeTcbPrivilege = *S-1-5-32-544')
    $script:WinEnsTestApplied = New-Object System.Collections.Generic.List[object]

    Mock Show-Info {}
    Mock Show-Warning {}
    Mock Show-Success {}
    Mock Show-TableRow {}
    Mock Save-Backup {}
    Mock Save-GlobalInfo {}
    Mock Exit-WithError { throw "Exit-WithError: $Message" }
    Mock Export-SecurityPolicyLines { return , $script:WinEnsTestLines }
    # Only these names exist on the test computer
    Mock Resolve-PrivilegeSetAccountSid {
      switch ($Identity) {
        'Administradores' { return 'S-1-5-32-544' }
        'Usuarios' { return 'S-1-5-32-545' }
        default { return $null }
      }
    }
  }

  Describe 'ConvertTo-NormalizedPrivilegeSet' {
    It 'translates names, keeps SID tokens and sorts the set' {
      $set = ConvertTo-NormalizedPrivilegeSet -Source 'Usuarios, *S-1-5-32-544,Administradores'
      $set.Tokens | Should -Be @('*S-1-5-32-544', '*S-1-5-32-545')
      $set.Unresolved | Should -BeNullOrEmpty
    }

    It 'keeps the names that cannot be translated and reports them' {
      $set = ConvertTo-NormalizedPrivilegeSet -Source @('*S-1-5-32-544', 'CuentaBorrada')
      $set.Tokens | Should -Contain 'CuentaBorrada'
      $set.Unresolved | Should -Be @('CuentaBorrada')
    }

    It 'removes them with -RemoveUnresolved' {
      $set = ConvertTo-NormalizedPrivilegeSet -Source @('*S-1-5-32-544', 'CuentaBorrada') -RemoveUnresolved
      $set.Tokens | Should -Be @('*S-1-5-32-544')
      $set.Unresolved | Should -Be @('CuentaBorrada')
    }

    It 'returns an empty set for <Name>' -ForEach @(
      @{ Name = 'no value'; Source = $null }
      @{ Name = 'an empty text'; Source = '' }
      @{ Name = 'an empty list'; Source = @() }
    ) {
      @((ConvertTo-NormalizedPrivilegeSet -Source $Source).Tokens).Count | Should -Be 0
    }

    It 'accepts lists that are not arrays' {
      $list = New-Object System.Collections.Generic.List[object]
      $list.Add('*S-1-5-32-545')
      $list.Add('*S-1-5-32-544')
      (ConvertTo-NormalizedPrivilegeSet -Source $list).Tokens | Should -Be @('*S-1-5-32-544', '*S-1-5-32-545')
    }
  }

  Describe 'Test-SecurityTemplateEntry' {
    It 'rejects a value with an equals sign' {
      Test-SecurityTemplateEntry -Property 'SeTcbPrivilege' -Value '*S-1-5-32-544 = 1' | Should -BeFalse
    }
  }

  Describe 'Get-SecurityValueProblem' {
    It 'accepts <Name>' -ForEach @(
      @{ Name = 'a lockout threshold of 0 (below the profile minimum, but valid)'; Area = 'System Access'; Property = 'LockoutBadCount'; Expected = 5; Value = 0 }
      @{ Name = 'a maximum password age of -1'; Area = 'System Access'; Property = 'MaximumPasswordAge'; Expected = 60; Value = -1 }
      @{ Name = 'an audit value of 3'; Area = 'Event Audit'; Property = 'AuditLogonEvents'; Expected = 3; Value = '3' }
      @{ Name = 'an unknown integer setting'; Area = 'Kerberos Policy'; Property = 'MaxTicketAge'; Expected = 10; Value = 10 }
      @{ Name = 'an account name of System Access'; Area = 'System Access'; Property = 'NewGuestName'; Expected = '"Invitado"'; Value = '"Invitado2"' }
      @{ Name = 'a list of SIDs'; Area = 'Privilege Rights'; Property = 'SeTcbPrivilege'; Expected = @(); Value = '*S-1-5-32-544,*S-1-5-21-1-2-3-500' }
      @{ Name = 'account names'; Area = 'Privilege Rights'; Property = 'SeTcbPrivilege'; Expected = @(); Value = @('NT AUTHORITY\SYSTEM', 'Administradores') }
      @{ Name = 'a registry value of the policy type'; Area = 'Registry Values'; Property = 'MACHINE\System\CurrentControlSet\Control\Lsa\LimitBlankPasswordUse'; Expected = '4,1'; Value = '4,0' }
      @{ Name = 'no value'; Area = 'System Access'; Property = 'LockoutBadCount'; Expected = 5; Value = $null }
    ) {
      $policy = New-TestSecurityPolicy -Area $Area -Property $Property -ExpectedValue $Expected -ComparisonMethod 'AllowedValues'
      Get-SecurityValueProblem -PolicyMeta $policy -Value $Value | Should -BeNullOrEmpty
    }

    It 'rejects <Name>' -ForEach @(
      @{ Name = 'a text in an integer setting'; Area = 'System Access'; Property = 'LockoutBadCount'; Expected = 5; Value = 'abc' }
      @{ Name = 'a value above the Windows limit'; Area = 'System Access'; Property = 'LockoutBadCount'; Expected = 5; Value = 1000 }
      @{ Name = 'an audit value of 4'; Area = 'Event Audit'; Property = 'AuditLogonEvents'; Expected = 3; Value = 4 }
      @{ Name = 'a value with an equals sign'; Area = 'System Access'; Property = 'LockoutBadCount'; Expected = 5; Value = '1 = 2' }
      @{ Name = 'a malformed SID'; Area = 'Privilege Rights'; Property = 'SeTcbPrivilege'; Expected = @(); Value = '*S-1-5-32-544x' }
      @{ Name = 'an account name with an asterisk'; Area = 'Privilege Rights'; Property = 'SeTcbPrivilege'; Expected = @(); Value = '*S-1-5-32-544,Todos*' }
      @{ Name = 'an account name with quotes'; Area = 'Privilege Rights'; Property = 'SeTcbPrivilege'; Expected = @(); Value = '"Administradores"' }
      @{ Name = 'a registry value without type'; Area = 'Registry Values'; Property = 'MACHINE\Software\Test'; Expected = '4,1'; Value = 'abc' }
      @{ Name = 'a registry value of another type'; Area = 'Registry Values'; Property = 'MACHINE\Software\Test'; Expected = '4,1'; Value = '1,"1"' }
    ) {
      $policy = New-TestSecurityPolicy -Area $Area -Property $Property -ExpectedValue $Expected -ComparisonMethod 'AllowedValues'
      Get-SecurityValueProblem -PolicyMeta $policy -Value $Value | Should -Not -BeNullOrEmpty
    }
  }

  Describe 'Security policy actions' {
    BeforeEach {
      # secedit is never run: the settings that would be applied are recorded
      Mock Invoke-SecurityTemplate {
        $copy = [ordered]@{}
        foreach ($key in $Settings.Keys) { $copy[$key] = $Settings[$key] }
        $script:WinEnsTestApplied.Add([PSCustomObject]@{ Area = $Area; Settings = $copy })
      }
    }

    Describe 'Invoke-SecurityPolicy with PrivilegeSet' {
      It 'is compliant when the sets match, whatever the order and the form of the entries' {
        $script:WinEnsTestLines = @('[Privilege Rights]', 'SeTcbPrivilege = *S-1-5-32-545,*S-1-5-32-544')
        $policy = New-TestSecurityPolicy -ExpectedValue @('Administradores', '*S-1-5-32-545')
        Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
        $policy.IsValid | Should -BeTrue
        $policy.CurrentValue | Should -Be '*S-1-5-32-544,*S-1-5-32-545'
        $policy.ExpectedValue | Should -Be '*S-1-5-32-544,*S-1-5-32-545'
      }

      It 'is compliant with an empty right that is not in the export' {
        $script:WinEnsTestLines = @('[Privilege Rights]')
        $policy = New-TestSecurityPolicy -ExpectedValue @()
        Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
        $policy.IsValid | Should -BeTrue
        $policy.CurrentValue | Should -BeNullOrEmpty
      }

      It 'does not stop the Test with an untranslatable entry (RemoveUnknownPrivilegeSetEntries = <Remove>)' -ForEach @(
        @{ Remove = $false }
        @{ Remove = $true }
      ) {
        $script:Config.RemoveUnknownPrivilegeSetEntries = $Remove
        $script:WinEnsTestLines = @('[Privilege Rights]', 'SeTcbPrivilege = *S-1-5-32-544,CuentaBorrada')
        $policy = New-TestSecurityPolicy
        Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
        Should -Invoke Exit-WithError -Times 0 -Exactly
        $policy.Initialized | Should -BeTrue
        $policy.IsValid | Should -BeFalse
        $policy.UnresolvedEntries | Should -Be @('CuentaBorrada')
        $policy.CurrentValue | Should -BeLike '*CuentaBorrada*'
      }

      It 'keeps the exported text in the backup (format 3)' {
        $script:WinEnsTestLines = @('[Privilege Rights]', 'SeTcbPrivilege = CuentaBorrada,*S-1-5-32-544')
        $policy = New-TestSecurityPolicy
        $backup = [ordered]@{}
        Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
        Invoke-TestSecurityAction -PolicyMeta $policy -Backup $backup -Action 'Backup'
        $entry = $backup['TestPolicy']
        $entry.WinEnsBackupEntry | Should -Be 3
        $entry.Raw | Should -Be 'CuentaBorrada,*S-1-5-32-544'
        $entry.Value | Should -Be $policy.CurrentValue
        $entry.Exists | Should -BeTrue
        $entry.Area | Should -Be 'Privilege Rights'
        $entry.Property | Should -Be 'SeTcbPrivilege'
        Should -Invoke Save-Backup -Times 1 -Exactly
      }

      Context 'ToleratedValues' {
        It 'is compliant when only tolerated entries are present in addition to the expected ones' {
          $script:WinEnsTestLines = @('[Privilege Rights]', 'SeTcbPrivilege = *S-1-5-32-544,*S-1-5-83-0')
          $policy = New-TestSecurityPolicy -Extra @{ ToleratedValues = @('*S-1-5-83-0', '*S-1-5-80-0') }
          Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
          $policy.IsValid | Should -BeTrue
          $policy.ToleratedEntries | Should -Be @('*S-1-5-83-0')
          Should -Invoke Show-Warning -ParameterFilter { $Message -like '*toleradas*' -and $NoConsole }
        }

        It 'is not compliant with other additional entries' {
          $script:WinEnsTestLines = @('[Privilege Rights]', 'SeTcbPrivilege = *S-1-5-32-544,*S-1-5-83-0,*S-1-1-0')
          $policy = New-TestSecurityPolicy -Extra @{ ToleratedValues = @('*S-1-5-83-0') }
          Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
          $policy.IsValid | Should -BeFalse
        }

        It 'still requires the expected entries' {
          $script:WinEnsTestLines = @('[Privilege Rights]', 'SeTcbPrivilege = *S-1-5-83-0')
          $policy = New-TestSecurityPolicy -Extra @{ ToleratedValues = @('*S-1-5-83-0') }
          Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
          $policy.IsValid | Should -BeFalse
        }

        It 'keeps the tolerated entries that are present when adjusting the policy' {
          $script:WinEnsTestLines = @('[Privilege Rights]', 'SeTcbPrivilege = *S-1-5-83-0,*S-1-1-0')
          $policy = New-TestSecurityPolicy -Extra @{ ToleratedValues = @('*S-1-5-83-0', '*S-1-5-80-0') }
          Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
          Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Set'
          $script:WinEnsTestApplied.Count | Should -Be 1
          $script:WinEnsTestApplied[0].Settings['SeTcbPrivilege'] | Should -Be @('*S-1-5-32-544', '*S-1-5-83-0')
        }
      }

      Context 'Set' {
        It 'writes the expected set' {
          $script:WinEnsTestLines = @('[Privilege Rights]', 'SeTcbPrivilege = *S-1-1-0')
          $policy = New-TestSecurityPolicy -ExpectedValue @('Administradores')
          Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
          Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Set'
          $script:WinEnsTestApplied[0].Area | Should -Be 'Privilege Rights'
          $script:WinEnsTestApplied[0].Settings['SeTcbPrivilege'] | Should -Be @('*S-1-5-32-544')
        }

        It 'cannot adjust an expected name that cannot be translated without RemoveUnknownPrivilegeSetEntries' {
          $script:WinEnsTestLines = @('[Privilege Rights]', 'SeTcbPrivilege = *S-1-1-0')
          $policy = New-TestSecurityPolicy -ExpectedValue @('*S-1-5-32-544', 'CuentaInexistente')
          Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
          Should -Invoke Exit-WithError -Times 0 -Exactly
          { Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Set' } | Should -Throw '*RemoveUnknownPrivilegeSetEntries*'
          $script:WinEnsTestApplied.Count | Should -Be 0
        }

        It 'removes the expected names that cannot be translated with RemoveUnknownPrivilegeSetEntries' {
          $script:Config.RemoveUnknownPrivilegeSetEntries = $true
          $script:WinEnsTestLines = @('[Privilege Rights]', 'SeTcbPrivilege = *S-1-1-0')
          $policy = New-TestSecurityPolicy -ExpectedValue @('*S-1-5-32-544', 'CuentaInexistente')
          Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
          Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Set'
          $script:WinEnsTestApplied[0].Settings['SeTcbPrivilege'] | Should -Be @('*S-1-5-32-544')
        }

        It 'does not adjust a justified exception without an alternative value' {
          $script:WinEnsTestLines = @('[Privilege Rights]', 'SeTcbPrivilege = *S-1-1-0')
          $exception = [PSCustomObject]@{ Justification = 'Prueba'; ApprovedBy = ''; Date = '2026-01-01'; HasValue = $false; Value = $null }
          $policy = New-TestSecurityPolicy -Extra @{ Exception = $exception }
          Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
          Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Set'
          $script:WinEnsTestApplied.Count | Should -Be 0
        }
      }

      It 'passes the policy metadata to the table row' {
        $policy = New-TestSecurityPolicy
        Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
        Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Test'
        Should -Invoke Show-TableRow -Times 1 -Exactly -ParameterFilter { $PolicyMeta.Name -eq 'TestPolicy' }
      }
    }

    Describe 'Invoke-SecurityPolicy with the shared comparison methods' {
      It 'evaluates <Method> (<Current> → <Expected>)' -ForEach @(
        @{ Method = 'AllowedValues'; Current = 0; Extra = @{ AllowedValues = @(0) }; ExpectedValue = 0; Expected = $true }
        @{ Method = 'AllowedValues'; Current = 1; Extra = @{ AllowedValues = @(0) }; ExpectedValue = 0; Expected = $false }
        @{ Method = 'LessOrEqual'; Current = 3; Extra = @{ MinimumValue = 1 }; ExpectedValue = 5; Expected = $true }
        @{ Method = 'LessOrEqual'; Current = 0; Extra = @{ MinimumValue = 1 }; ExpectedValue = 5; Expected = $false }
        @{ Method = 'GreaterOrEqual'; Current = 24; Extra = @{}; ExpectedValue = 24; Expected = $true }
        @{ Method = 'NotEmpty'; Current = 3; Extra = @{}; ExpectedValue = $null; Expected = $true }
      ) {
        $script:WinEnsTestLines = @('[System Access]', "LockoutBadCount = $Current")
        $policy = New-TestSecurityPolicy -Area 'System Access' -Property 'LockoutBadCount' -ExpectedValue $ExpectedValue -ComparisonMethod $Method -Extra $Extra
        Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
        $policy.IsValid | Should -Be $Expected
        $policy.CurrentValue | Should -Be $Current
      }

      It 'is not compliant when the setting is missing' {
        $script:WinEnsTestLines = @('[System Access]')
        $policy = New-TestSecurityPolicy -Area 'System Access' -Property 'LockoutBadCount' -ExpectedValue 5 -ComparisonMethod 'LessOrEqual' -Extra @{ MinimumValue = 1 }
        Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
        $policy.IsValid | Should -BeFalse
        $policy.CurrentValue | Should -BeNullOrEmpty
      }

      It 'reports an AllowedValues policy without allowed values instead of failing silently' {
        $policy = New-TestSecurityPolicy -Area 'System Access' -Property 'LockoutBadCount' -ExpectedValue 0 -ComparisonMethod 'AllowedValues'
        { Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize' } | Should -Throw 'Exit-WithError*'
        $policy.Initialized | Should -BeFalse
      }
    }

    Describe 'Invoke-SecurityPolicy Restore' {
      BeforeEach {
        $script:Info = [PSCustomObject]@{ Action = 'Restore'; ManualActions = @() }
      }

      It 'restores a plain value of a 2.0.0 backup' {
        $policy = New-TestSecurityPolicy -Area 'System Access' -Property 'LockoutBadCount' -ExpectedValue 5 -ComparisonMethod 'LessOrEqual'
        Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
        Invoke-TestSecurityAction -PolicyMeta $policy -Backup ([ordered]@{ TestPolicy = 0 }) -Action 'Restore'
        $script:WinEnsTestApplied[0].Settings['LockoutBadCount'] | Should -Be 0
      }

      It 'restores the value of a format 3 entry' {
        $policy = New-TestSecurityPolicy -Area 'System Access' -Property 'LockoutBadCount' -ExpectedValue 5 -ComparisonMethod 'LessOrEqual'
        Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
        $entry = @{ WinEnsBackupEntry = 3; Value = 10; Exists = $true; Area = 'System Access'; Property = 'LockoutBadCount'; Raw = $null }
        Invoke-TestSecurityAction -PolicyMeta $policy -Backup ([ordered]@{ TestPolicy = $entry }) -Action 'Restore'
        $script:WinEnsTestApplied[0].Settings['LockoutBadCount'] | Should -Be 10
      }

      It 'refuses <Name>' -ForEach @(
        @{ Name = 'a text in an integer setting'; Value = 'abc' }
        @{ Name = 'a value outside the Windows range'; Value = 100000 }
        @{ Name = 'an injected line'; Value = "5`r`n[Privilege Rights]`r`nSeDebugPrivilege = *S-1-1-0" }
        @{ Name = 'a dictionary'; Value = @{ a = 1 } }
      ) {
        $policy = New-TestSecurityPolicy -Area 'System Access' -Property 'LockoutBadCount' -ExpectedValue 5 -ComparisonMethod 'LessOrEqual'
        Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
        { Invoke-TestSecurityAction -PolicyMeta $policy -Backup ([ordered]@{ TestPolicy = $Value }) -Action 'Restore' } | Should -Throw '*no válido*'
        $script:WinEnsTestApplied.Count | Should -Be 0
      }

      It 'refuses a user right with a malformed entry' {
        $policy = New-TestSecurityPolicy
        Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
        $entry = @{ WinEnsBackupEntry = 3; Value = '*S-1-5-32-544'; Exists = $true; Area = 'Privilege Rights'; Property = 'SeTcbPrivilege'; Raw = '*S-1-5-32-544,*S-1-1-0;x' }
        { Invoke-TestSecurityAction -PolicyMeta $policy -Backup ([ordered]@{ TestPolicy = $entry }) -Action 'Restore' } | Should -Throw '*no válido*'
        $script:WinEnsTestApplied.Count | Should -Be 0
      }

      It 'restores the exported text of a user right, keeping SIDs that cannot be translated' {
        $policy = New-TestSecurityPolicy
        Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
        $entry = @{ WinEnsBackupEntry = 3; Value = '*S-1-5-32-544'; Exists = $true; Area = 'Privilege Rights'; Property = 'SeTcbPrivilege'; Raw = '*S-1-5-32-544,*S-1-5-21-1-2-3-1001' }
        Invoke-TestSecurityAction -PolicyMeta $policy -Backup ([ordered]@{ TestPolicy = $entry }) -Action 'Restore'
        $script:WinEnsTestApplied[0].Settings['SeTcbPrivilege'] | Should -Be @('*S-1-5-21-1-2-3-1001', '*S-1-5-32-544')
      }

      It 'does not restore account names that no longer exist and reports them' {
        $policy = New-TestSecurityPolicy
        Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
        $entry = @{ WinEnsBackupEntry = 3; Value = '*S-1-5-32-545,CuentaBorrada'; Exists = $true; Area = 'Privilege Rights'; Property = 'SeTcbPrivilege'; Raw = 'Usuarios,CuentaBorrada' }
        Invoke-TestSecurityAction -PolicyMeta $policy -Backup ([ordered]@{ TestPolicy = $entry }) -Action 'Restore'
        $script:WinEnsTestApplied[0].Settings['SeTcbPrivilege'] | Should -Be @('*S-1-5-32-545')
        @($script:Info.ManualActions | Where-Object { $_.Policy -eq 'TestPolicy' -and $_.Reason -like '*CuentaBorrada*' }).Count | Should -Be 1
      }

      It 'empties a user right that had no entries originally' {
        $policy = New-TestSecurityPolicy
        Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
        $entry = @{ WinEnsBackupEntry = 3; Value = $null; Exists = $false; Area = 'Privilege Rights'; Property = 'SeTcbPrivilege'; Raw = $null }
        Invoke-TestSecurityAction -PolicyMeta $policy -Backup ([ordered]@{ TestPolicy = $entry }) -Action 'Restore'
        $script:WinEnsTestApplied.Count | Should -Be 1
        @($script:WinEnsTestApplied[0].Settings['SeTcbPrivilege']).Count | Should -Be 0
      }

      It 'does not write to another setting when the definition of the policy has changed' {
        $policy = New-TestSecurityPolicy -Area 'System Access' -Property 'LockoutBadCount' -ExpectedValue 5 -ComparisonMethod 'LessOrEqual'
        Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
        $entry = @{ WinEnsBackupEntry = 3; Value = 0; Exists = $true; Area = 'System Access'; Property = 'MinimumPasswordAge'; Raw = $null }
        Invoke-TestSecurityAction -PolicyMeta $policy -Backup ([ordered]@{ TestPolicy = $entry }) -Action 'Restore'
        $script:WinEnsTestApplied.Count | Should -Be 0
        @($script:Info.ManualActions | Where-Object { $_.Reason -eq 'La definición de la política ha cambiado desde la copia' }).Count | Should -Be 1
      }

      It 'keeps the current value when the setting had no value originally' {
        $policy = New-TestSecurityPolicy -Area 'System Access' -Property 'LockoutBadCount' -ExpectedValue 5 -ComparisonMethod 'LessOrEqual'
        Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
        $entry = @{ WinEnsBackupEntry = 3; Value = $null; Exists = $false; Area = 'System Access'; Property = 'LockoutBadCount'; Raw = $null }
        Invoke-TestSecurityAction -PolicyMeta $policy -Backup ([ordered]@{ TestPolicy = $entry }) -Action 'Restore'
        $script:WinEnsTestApplied.Count | Should -Be 0
        Should -Invoke Show-Warning -ParameterFilter { $Message -like '*no se puede eliminar con secedit*' }
      }

      Context 'RestorePending' {
        It 'plans a policy whose value differs from the backup' {
          $policy = New-TestSecurityPolicy -Area 'System Access' -Property 'LockoutBadCount' -ExpectedValue 5 -ComparisonMethod 'LessOrEqual'
          Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
          Invoke-TestSecurityAction -PolicyMeta $policy -Backup ([ordered]@{ TestPolicy = 0 }) -Action 'RestorePending'
          $policy.RestorePending | Should -BeTrue
          $policy.RestoreUnavailable | Should -BeFalse
        }

        It 'reports an invalid backup value before anything is changed and does not plan it' {
          Mock Exit-WithError {}
          $policy = New-TestSecurityPolicy -Area 'System Access' -Property 'LockoutBadCount' -ExpectedValue 5 -ComparisonMethod 'LessOrEqual'
          Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
          Invoke-TestSecurityAction -PolicyMeta $policy -Backup ([ordered]@{ TestPolicy = 'abc' }) -Action 'RestorePending'
          Should -Invoke Exit-WithError -Times 1 -Exactly -ParameterFilter { $Message -like '*no válido*' }
          $policy.RestorePending | Should -BeFalse
          $policy.RestoreUnavailable | Should -BeTrue
        }

        It 'does not plan a policy whose definition has changed' {
          $policy = New-TestSecurityPolicy
          Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
          $entry = @{ WinEnsBackupEntry = 3; Value = '*S-1-1-0'; Exists = $true; Area = 'Privilege Rights'; Property = 'SeDebugPrivilege'; Raw = '*S-1-1-0' }
          Invoke-TestSecurityAction -PolicyMeta $policy -Backup ([ordered]@{ TestPolicy = $entry }) -Action 'RestorePending'
          $policy.RestorePending | Should -BeFalse
          $policy.RestoreUnavailable | Should -BeTrue
        }

        It 'compares user rights as sets' {
          $script:WinEnsTestLines = @('[Privilege Rights]', 'SeTcbPrivilege = *S-1-5-32-545,*S-1-5-32-544')
          $policy = New-TestSecurityPolicy
          Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
          $entry = @{ WinEnsBackupEntry = 3; Value = '*S-1-5-32-544,*S-1-5-32-545'; Exists = $true; Area = 'Privilege Rights'; Property = 'SeTcbPrivilege'; Raw = 'Usuarios,*S-1-5-32-544' }
          Invoke-TestSecurityAction -PolicyMeta $policy -Backup ([ordered]@{ TestPolicy = $entry }) -Action 'RestorePending'
          $policy.RestorePending | Should -BeFalse
        }
      }
    }

    Describe 'Invoke-SecurityPolicy Assert after a restore' {
      BeforeEach {
        $script:Info = [PSCustomObject]@{ Action = 'Restore'; ManualActions = @() }
      }

      It 'marks the policy as not validated and retries when it does not have the original value (<Name>)' -ForEach @(
        @{ Name = 'integer setting'; Area = 'System Access'; Property = 'LockoutBadCount'; Method = 'LessOrEqual'; Expected = 5; Entry = 0 }
        @{ Name = 'user right'; Area = 'Privilege Rights'; Property = 'SeTcbPrivilege'; Method = 'PrivilegeSet'; Expected = @('*S-1-5-32-544'); Entry = '*S-1-5-32-545' }
      ) {
        $policy = New-TestSecurityPolicy -Area $Area -Property $Property -ExpectedValue $Expected -ComparisonMethod $Method
        Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
        Invoke-TestSecurityAction -PolicyMeta $policy -Backup ([ordered]@{ TestPolicy = $Entry }) -Action 'Assert'
        $script:AnyPolicyNotValidated | Should -BeTrue
        $script:WinEnsTestApplied.Count | Should -Be 1
      }

      It 'does not mark a policy that has the original value' {
        $policy = New-TestSecurityPolicy -Area 'System Access' -Property 'LockoutBadCount' -ExpectedValue 5 -ComparisonMethod 'LessOrEqual'
        Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
        Invoke-TestSecurityAction -PolicyMeta $policy -Backup ([ordered]@{ TestPolicy = 3 }) -Action 'Assert'
        $script:AnyPolicyNotValidated | Should -BeFalse
        $script:WinEnsTestApplied.Count | Should -Be 0
      }

      It 'does not retry an invalid backup value, which was already reported' {
        $policy = New-TestSecurityPolicy -Area 'System Access' -Property 'LockoutBadCount' -ExpectedValue 5 -ComparisonMethod 'LessOrEqual'
        Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
        Invoke-TestSecurityAction -PolicyMeta $policy -Backup ([ordered]@{ TestPolicy = 'abc' }) -Action 'Assert'
        $script:AnyPolicyNotValidated | Should -BeFalse
        $script:WinEnsTestApplied.Count | Should -Be 0
      }
    }

    Describe 'Backup, JSON and restore round trip' {
      It 'restores the original value of <Name> from the saved file' -ForEach @(
        @{ Name = 'an integer setting'; Area = 'System Access'; Property = 'LockoutBadCount'; Method = 'LessOrEqual'; Expected = 5; Original = @('[System Access]', 'LockoutBadCount = 0'); Changed = @('[System Access]', 'LockoutBadCount = 5'); Restored = 0 }
        @{ Name = 'a user right'; Area = 'Privilege Rights'; Property = 'SeTcbPrivilege'; Method = 'PrivilegeSet'; Expected = @('*S-1-5-32-544'); Original = @('[Privilege Rights]', 'SeTcbPrivilege = *S-1-5-32-545,*S-1-5-32-544'); Changed = @('[Privilege Rights]', 'SeTcbPrivilege = *S-1-5-32-544'); Restored = @('*S-1-5-32-544', '*S-1-5-32-545') }
        @{ Name = 'an empty user right'; Area = 'Privilege Rights'; Property = 'SeTcbPrivilege'; Method = 'PrivilegeSet'; Expected = @('*S-1-5-32-544'); Original = @('[Privilege Rights]'); Changed = @('[Privilege Rights]', 'SeTcbPrivilege = *S-1-5-32-544'); Restored = @() }
      ) {
        # Backup of the original state
        $script:WinEnsTestLines = $Original
        $policy = New-TestSecurityPolicy -Area $Area -Property $Property -ExpectedValue $Expected -ComparisonMethod $Method
        $backup = [ordered]@{}
        Invoke-TestSecurityAction -PolicyMeta $policy -Action 'Initialize'
        Invoke-TestSecurityAction -PolicyMeta $policy -Backup $backup -Action 'Backup'
        $loaded = ConvertTo-HashtableRecursive ($backup | ConvertTo-Json -Depth 10 | ConvertFrom-Json)

        # Restore over the changed state
        $script:Info = [PSCustomObject]@{ Action = 'Restore'; ManualActions = @() }
        $script:SecpolLines = $null
        $script:WinEnsTestLines = $Changed
        $restoredPolicy = New-TestSecurityPolicy -Area $Area -Property $Property -ExpectedValue $Expected -ComparisonMethod $Method
        Invoke-TestSecurityAction -PolicyMeta $restoredPolicy -Action 'Initialize'
        Invoke-TestSecurityAction -PolicyMeta $restoredPolicy -Backup $loaded -Action 'RestorePending'
        $restoredPolicy.RestorePending | Should -BeTrue
        Invoke-TestSecurityAction -PolicyMeta $restoredPolicy -Backup $loaded -Action 'Restore'
        $script:WinEnsTestApplied.Count | Should -Be 1
        $value = $script:WinEnsTestApplied[0].Settings[$Property]
        if ($Method -eq 'PrivilegeSet') {
          Should -ActualValue @($value) -Be $Restored
        }
        else {
          $value | Should -Be $Restored
        }
      }
    }
  }

  Describe 'Invoke-SecurityTemplate' {
    BeforeAll {
      $script:TempFolder = Join-Path $TestDrive 'Temp'
      New-Item -Path $script:TempFolder -ItemType Directory -Force | Out-Null
    }

    BeforeEach {
      # The global BeforeEach resets the module state, including the temporary folder
      $script:TempFolder = Join-Path $TestDrive 'Temp'
      $script:WinEnsTestSecedit = @{ Template = $null; ExitCode = 0; WriteBlocked = $null }
      Mock secedit.exe {
        $cfgIndex = [array]::IndexOf(@($args), '/cfg')
        $cfgPath = $args[$cfgIndex + 1]
        $script:WinEnsTestSecedit.Template = Get-Content -LiteralPath $cfgPath -Encoding Unicode
        # Nobody can modify the template while secedit runs
        try {
          $stream = [System.IO.File]::Open($cfgPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Write, [System.IO.FileShare]::ReadWrite)
          $stream.Dispose()
          $script:WinEnsTestSecedit.WriteBlocked = $false
        }
        catch {
          $script:WinEnsTestSecedit.WriteBlocked = $true
        }
        # $LASTEXITCODE is global; Set-Variable avoids a $global: reference (PSAvoidGlobalVars)
        Set-Variable -Name LASTEXITCODE -Scope Global -Value $script:WinEnsTestSecedit.ExitCode
      }
    }

    AfterAll {
      $script:TempFolder = $null
    }

    It 'keeps the template locked while secedit runs and removes it afterwards' {
      Invoke-SecurityTemplate -Area 'System Access' -Settings ([ordered]@{ LockoutBadCount = 5 })
      $script:WinEnsTestSecedit.Template | Should -Contain 'LockoutBadCount = 5'
      $script:WinEnsTestSecedit.WriteBlocked | Should -BeTrue
      Get-ChildItem -LiteralPath $script:TempFolder | Should -BeNullOrEmpty
    }

    It 'refuses a template file that already exists' {
      $script:WinEnsTestPlanted = Join-Path $script:TempFolder 'planted.inf'
      Set-Content -LiteralPath $script:WinEnsTestPlanted -Value '[System Access]'
      Mock New-WinEnsTempFilePath { return $script:WinEnsTestPlanted } -ParameterFilter { $Extension -eq '.inf' }
      { Invoke-SecurityTemplate -Area 'System Access' -Settings ([ordered]@{ LockoutBadCount = 5 }) } | Should -Throw
      Should -Invoke secedit.exe -Times 0 -Exactly
      # Removed here so that later tests start with an empty temporary folder
      Remove-Item -LiteralPath $script:WinEnsTestPlanted -Force -ErrorAction SilentlyContinue
    }

    Context 'secedit ends with a non-zero code' {
      BeforeEach {
        $script:WinEnsTestSecedit.ExitCode = 3
      }

      It 'continues with a warning when a new export shows the value applied' {
        $script:WinEnsTestLines = @('[System Access]', 'LockoutBadCount = 5')
        { Invoke-SecurityTemplate -Area 'System Access' -Settings ([ordered]@{ LockoutBadCount = 5 }) } | Should -Not -Throw
        Should -Invoke Export-SecurityPolicyLines -Times 1 -Exactly
        Should -Invoke Show-Warning -Times 1 -Exactly -ParameterFilter { $Message -like '*código 3*' }
      }

      It 'compares user rights as sets of SIDs' {
        $script:WinEnsTestLines = @('[Privilege Rights]', 'SeTcbPrivilege = *S-1-5-32-545,*S-1-5-32-544')
        { Invoke-SecurityTemplate -Area 'Privilege Rights' -Settings ([ordered]@{ SeTcbPrivilege = @('Administradores', 'Usuarios') }) } | Should -Not -Throw
      }

      It 'throws when the value was not applied' {
        $script:WinEnsTestLines = @('[System Access]', 'LockoutBadCount = 3')
        { Invoke-SecurityTemplate -Area 'System Access' -Settings ([ordered]@{ LockoutBadCount = 5 }) } | Should -Throw '*código 3*'
      }

      It 'throws the secedit error when the new export fails' {
        Mock Export-SecurityPolicyLines { throw 'secedit /export ha terminado con el código 1.' }
        { Invoke-SecurityTemplate -Area 'System Access' -Settings ([ordered]@{ LockoutBadCount = 5 }) } | Should -Throw '*secedit /configure*'
        Get-ChildItem -LiteralPath $script:TempFolder | Should -BeNullOrEmpty
      }

      It 'clears the cached export' {
        $script:SecpolLines = @('cached')
        $script:WinEnsTestLines = @('[System Access]', 'LockoutBadCount = 3')
        { Invoke-SecurityTemplate -Area 'System Access' -Settings ([ordered]@{ LockoutBadCount = 5 }) } | Should -Throw
        $script:SecpolLines | Should -BeNullOrEmpty
      }
    }

    Context 'through the custom policy AccountLockoutDurationResetTime' {
      BeforeAll {
        # The policy is dot-sourced in the scope of the module, as Invoke-Group does
        . (Join-Path (Get-WinEnsRoot) 'Policies\OP_ACC_6\AccountLockoutDurationResetTime.ps1')
      }

      It 'applies both values when secedit only reports warnings' {
        $script:WinEnsTestSecedit.ExitCode = 3
        $script:WinEnsTestLines = @('[System Access]', 'LockoutDuration = -1', 'ResetLockoutCount = 15')
        $PolicyMeta.CurrentReset = 30
        { Set-LockoutValues -Duration -1 -Reset 15 } | Should -Not -Throw
        Should -Invoke secedit.exe -Times 2 -Exactly
      }

      It 'fails when a value was not applied' {
        $script:WinEnsTestSecedit.ExitCode = 3
        $script:WinEnsTestLines = @('[System Access]', 'LockoutDuration = 30', 'ResetLockoutCount = 30')
        $PolicyMeta.CurrentReset = 30
        { Set-LockoutValues -Duration -1 -Reset 15 } | Should -Throw '*código 3*'
      }
    }
  }

  Describe 'Open-SecurityTemplateFile' {
    It 'writes the template in UTF-16 with BOM and returns it open for reading only' {
      $path = Join-Path $TestDrive ('{0}.inf' -f [guid]::NewGuid().ToString('N'))
      $stream = Open-SecurityTemplateFile -Path $path -Lines @('[Unicode]', 'Unicode=yes')
      try {
        $stream.CanRead | Should -BeTrue
        $stream.CanWrite | Should -BeFalse
        { [System.IO.File]::Open($path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Write, [System.IO.FileShare]::ReadWrite).Dispose() } | Should -Throw
      }
      finally {
        $stream.Dispose()
      }
      $bytes = [System.IO.File]::ReadAllBytes($path)
      $bytes[0] | Should -Be 0xFF
      $bytes[1] | Should -Be 0xFE
      Get-Content -LiteralPath $path -Encoding Unicode | Should -Be @('[Unicode]', 'Unicode=yes')
    }
  }

  Describe 'Get-WinEnsTempFolder' {
    It 'refuses a temporary folder that is a junction or a symbolic link' {
      $script:TempFolder = Join-Path $TestDrive 'TempLink'
      New-Item -Path $script:TempFolder -ItemType Directory -Force | Out-Null
      Mock Get-Item { return [PSCustomObject]@{ Attributes = [System.IO.FileAttributes]'Directory, ReparsePoint' } } -ParameterFilter { $LiteralPath -eq $script:TempFolder }
      { Get-WinEnsTempFolder } | Should -Throw '*enlace*'
    }
  }
}
}
