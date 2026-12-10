###############################################################################
# AuditSubcategoryPolicy.Tests.ps1
# Pester 5+ tests for the advanced audit subcategory policies (Policy.AuditSubcategory.ps1): parsing of
# 'auditpol /backup' by column position and GUID (English and Spanish files, several encodings), the cached read,
# 'auditpol /set', backup entries of format 3 and the actions of the policy.
# auditpol.exe and the helpers that call it are always mocked: nothing is read from or written to the system.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery {
  . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
  Import-WinEnsForTest
}

InModuleScope WinEns {
Describe 'Audit subcategory policies' {
  BeforeAll {
    Reset-WinEnsState

    # Lines of 'auditpol /backup' on an English system (auditpol writes the GUIDs in lower case). Credential
    # Validation = 1, Security Group Management = 3, Logoff = 0, Account Lockout = 2
    function Get-TestAuditCsvEnglish {
      return , @(
        'Machine Name,Policy Target,Subcategory,Subcategory GUID,Inclusion Setting,Exclusion Setting,Setting Value'
        'PC-TEST,System,Audit Credential Validation,{0cce923f-69ae-11d9-bed3-505054503030},Success,,1'
        'PC-TEST,System,Audit Security Group Management,{0cce9237-69ae-11d9-bed3-505054503030},Success and Failure,,3'
        'PC-TEST,System,Audit Logoff,{0cce9216-69ae-11d9-bed3-505054503030},No Auditing,,0'
        'PC-TEST,System,Audit Account Lockout,{0cce9217-69ae-11d9-bed3-505054503030},Failure,,2'
        'PC-TEST,,Option:CrashOnAuditFail,,Disabled,,0'
        'PC-TEST,,Option:AuditBaseObjects,,Disabled,,0'
        'PC-TEST,,FileGlobalSacl,,,,'
      )
    }

    # The same audit policy on a Spanish system: localised header, target and inclusion texts
    function Get-TestAuditCsvSpanish {
      return , @(
        'Nombre de equipo,Destino de directiva,Subcategoría,GUID de subcategoría,Configuración de inclusión,Configuración de exclusión,Valor de configuración'
        'EQUIPO-PRUEBA,Sistema,Auditar validación de credenciales,{0cce923f-69ae-11d9-bed3-505054503030},Aciertos,,1'
        'EQUIPO-PRUEBA,Sistema,Auditar administración de grupos de seguridad,{0cce9237-69ae-11d9-bed3-505054503030},Aciertos y errores,,3'
        'EQUIPO-PRUEBA,Sistema,Auditar cerrar sesión,{0cce9216-69ae-11d9-bed3-505054503030},Sin auditoría,,0'
        'EQUIPO-PRUEBA,Sistema,Auditar bloqueo de cuenta,{0cce9217-69ae-11d9-bed3-505054503030},Errores,,2'
        'EQUIPO-PRUEBA,,Option:CrashOnAuditFail,,Deshabilitado,,0'
        'EQUIPO-PRUEBA,,Option:AuditBaseObjects,,Deshabilitado,,0'
      )
    }

    # Encodes text lines as auditpol could write them
    function ConvertTo-TestAuditBytes {
      param(
        [string[]]$Lines,
        [string]$Encoding
      )
      $text = ($Lines -join "`r`n") + "`r`n"
      switch ($Encoding) {
        'Utf16Bom' { return , [byte[]]([System.Text.Encoding]::Unicode.GetPreamble() + [System.Text.Encoding]::Unicode.GetBytes($text)) }
        'Utf16' { return , [byte[]]([System.Text.Encoding]::Unicode.GetBytes($text)) }
        'Utf8Bom' { return , [byte[]]((New-Object System.Text.UTF8Encoding($true)).GetPreamble() + [System.Text.Encoding]::UTF8.GetBytes($text)) }
        default { return , [byte[]]([System.Text.Encoding]::UTF8.GetBytes($text)) }
      }
    }

    # Builds the metadata of an audit subcategory policy as Invoke-Group leaves it after loading it
    function New-TestAuditPolicy {
      param(
        [string]$Name = 'Audit_CredentialValidation',
        [string]$Guid = '{0CCE923F-69AE-11D9-BED3-505054503030}',
        [object]$ExpectedValue = 'SuccessAndFailure'
      )
      return [PSCustomObject]@{
        Name             = $Name
        Description      = 'Auditoría de prueba'
        Type             = 'AuditSubcategory'
        SubcategoryGuid  = $Guid
        ExpectedValue    = $ExpectedValue
        ComparisonMethod = 'AuditSetting'
        Exception        = $null
        NotApplicable    = $null
        Initialized      = $false
        IsValid          = $false
        CurrentValue     = $null
      }
    }

    # Runs one action of an audit subcategory policy with the usual parameters
    function Invoke-TestAuditAction {
      param(
        [PSCustomObject]$PolicyMeta,
        [System.Collections.IDictionary]$Backup = [ordered]@{},
        [string]$Action
      )
      Invoke-AuditSubcategoryPolicy -GroupName 'TEST' -PolicyInfo ([PSCustomObject]@{ Name = $PolicyMeta.Name }) -PolicyMeta $PolicyMeta -Backup $Backup -Action $Action
    }
  }

  AfterAll {
    $script:AuditPolicyLines = $null
    Reset-WinEnsState
  }

  BeforeEach {
    Reset-WinEnsState
    # Reset-WinEnsState does not own the cache of this policy type
    $script:AuditPolicyLines = $null
    $script:Config = @{ StopOnProfileError = $true; EnforceMinimumPolicyValues = $false }
    $script:Info = [PSCustomObject]@{ Action = 'Set'; ManualActions = @() }

    Mock Show-Info {}
    Mock Show-Warning {}
    Mock Show-Success {}
    Mock Show-TableRow {}
    Mock Save-Backup {}
    Mock Save-GlobalInfo {}
    Mock Exit-WithError { throw "Exit-WithError: $Message" }
  }

  Describe 'Setting values' {
    It 'converts <Text> to <Number>' -ForEach @(
      @{ Text = 'NoAuditing'; Number = 0 }
      @{ Text = 'Success'; Number = 1 }
      @{ Text = 'failure'; Number = 2 }
      @{ Text = 'SUCCESSANDFAILURE'; Number = 3 }
      @{ Text = '3'; Number = 3 }
    ) {
      ConvertTo-AuditSettingNumber $Text | Should -Be $Number
    }

    It 'rejects <Text>' -ForEach @(
      @{ Text = 'Both' }
      @{ Text = '4' }
      @{ Text = '-1' }
      @{ Text = $null }
      @{ Text = $true }
    ) {
      ConvertTo-AuditSettingNumber $Text | Should -BeNullOrEmpty
    }

    It 'shows <Number> as <Label>' -ForEach @(
      @{ Number = 0; Label = 'Sin auditoría' }
      @{ Number = 1; Label = 'Aciertos' }
      @{ Number = 2; Label = 'Errores' }
      @{ Number = 3; Label = 'Aciertos y errores' }
    ) {
      Get-AuditSettingLabel $Number | Should -Be $Label
      Get-AuditSettingLabel (ConvertTo-AuditSettingName $Number) | Should -Be $Label
    }

    It 'shows no label for a missing value' {
      Get-AuditSettingLabel $null | Should -BeNullOrEmpty
    }

    It 'accepts only GUIDs with braces' {
      Test-AuditSubcategoryGuid '{0cce923f-69ae-11d9-bed3-505054503030}' | Should -BeTrue
      Test-AuditSubcategoryGuid '0CCE923F-69AE-11D9-BED3-505054503030' | Should -BeFalse
      Test-AuditSubcategoryGuid '{0CCE923F-69AE-11D9-BED3-505054503030} /remove' | Should -BeFalse
      Test-AuditSubcategoryGuid 5 | Should -BeFalse
    }
  }

  Describe 'ConvertFrom-AuditPolicyBackupLines' {
    It 'reads the same settings from an English and a Spanish file' {
      $english = ConvertFrom-AuditPolicyBackupLines -Lines (Get-TestAuditCsvEnglish)
      $spanish = ConvertFrom-AuditPolicyBackupLines -Lines (Get-TestAuditCsvSpanish)
      $english.Settings.Count | Should -Be 4
      $spanish.Settings.Count | Should -Be 4
      foreach ($key in $english.Settings.Keys) {
        $spanish.Settings[$key] | Should -Be $english.Settings[$key]
      }
      $english.Settings['{0CCE923F-69AE-11D9-BED3-505054503030}'] | Should -Be 1
      $english.Settings['{0CCE9237-69AE-11D9-BED3-505054503030}'] | Should -Be 3
      $english.Settings['{0CCE9216-69AE-11D9-BED3-505054503030}'] | Should -Be 0
      $english.Settings['{0CCE9217-69AE-11D9-BED3-505054503030}'] | Should -Be 2
    }

    It 'leaves out the header, the options and the global SACLs' {
      $parsed = ConvertFrom-AuditPolicyBackupLines -Lines (Get-TestAuditCsvEnglish)
      @($parsed.Settings.Keys | Where-Object { $_ -notmatch '^\{0CCE' }).Count | Should -Be 0
    }

    It 'reads a quoted name with a comma' {
      $parsed = ConvertFrom-AuditPolicyBackupLines -Lines @('PC-TEST,System,"Audit Special Logon, test",{0cce921b-69ae-11d9-bed3-505054503030},Success,,1')
      $parsed.Settings['{0CCE921B-69AE-11D9-BED3-505054503030}'] | Should -Be 1
    }

    It 'reads a line with an unquoted comma in the name from the end' {
      $parsed = ConvertFrom-AuditPolicyBackupLines -Lines @('EQUIPO-PRUEBA,Sistema,Auditar inicio de sesión, especial,{0cce921b-69ae-11d9-bed3-505054503030},Errores,,2')
      $parsed.Settings['{0CCE921B-69AE-11D9-BED3-505054503030}'] | Should -Be 2
    }

    It 'uses the first line of a repeated subcategory and reports it' {
      $parsed = ConvertFrom-AuditPolicyBackupLines -Lines @(
        'PC-TEST,System,Audit Logoff,{0cce9216-69ae-11d9-bed3-505054503030},Success,,1'
        'PC-TEST,System,Audit Logoff,{0cce9216-69ae-11d9-bed3-505054503030},No Auditing,,0'
      )
      $parsed.Settings['{0CCE9216-69AE-11D9-BED3-505054503030}'] | Should -Be 1
      $parsed.Duplicates | Should -Be @('{0CCE9216-69AE-11D9-BED3-505054503030}')
    }

    It 'ignores the lines of a per-user policy' {
      $parsed = ConvertFrom-AuditPolicyBackupLines -Lines @(
        'PC-TEST,S-1-5-21-1-2-3-1001,Audit Logoff,{0cce9216-69ae-11d9-bed3-505054503030},Success,,1'
        'PC-TEST,System,Audit Logoff,{0cce9216-69ae-11d9-bed3-505054503030},No Auditing,,0'
      )
      $parsed.Settings['{0CCE9216-69AE-11D9-BED3-505054503030}'] | Should -Be 0
      @($parsed.Duplicates).Count | Should -Be 0
    }

    It 'keeps a subcategory whose value is not a valid number without a value' {
      $parsed = ConvertFrom-AuditPolicyBackupLines -Lines @('PC-TEST,System,Audit Logoff,{0cce9216-69ae-11d9-bed3-505054503030},Success,,7')
      $parsed.Settings.ContainsKey('{0CCE9216-69AE-11D9-BED3-505054503030}') | Should -BeTrue
      $parsed.Settings['{0CCE9216-69AE-11D9-BED3-505054503030}'] | Should -BeNullOrEmpty
    }

    It 'returns no setting for no lines' {
      (ConvertFrom-AuditPolicyBackupLines -Lines @()).Settings.Count | Should -Be 0
    }
  }

  Describe 'Get-AuditSubcategoryState' {
    BeforeEach {
      $script:WinEnsTestAuditLines = Get-TestAuditCsvSpanish
      Mock Get-AuditPolicyBackupLines { return , $script:WinEnsTestAuditLines }
    }

    It 'matches the GUID in any case and caches the read' {
      $first = Get-AuditSubcategoryState -Guid '{0CCE9237-69AE-11D9-BED3-505054503030}'
      $second = Get-AuditSubcategoryState -Guid '{0cce9217-69ae-11d9-bed3-505054503030}'
      $first.Found | Should -BeTrue
      $first.Value | Should -Be 3
      $second.Value | Should -Be 2
      Should -Invoke Get-AuditPolicyBackupLines -Times 1 -Exactly
    }

    It 'reports a subcategory that is not in the file' {
      (Get-AuditSubcategoryState -Guid '{0CCE9999-69AE-11D9-BED3-505054503030}').Found | Should -BeFalse
    }

    It 'throws when the file holds no subcategory' {
      $script:WinEnsTestAuditLines = @('Machine Name,Policy Target,Subcategory,Subcategory GUID,Inclusion Setting,Exclusion Setting,Setting Value', 'PC-TEST,,Option:CrashOnAuditFail,,Disabled,,0')
      { Get-AuditSubcategoryState -Guid '{0CCE923F-69AE-11D9-BED3-505054503030}' } | Should -Throw '*ninguna subcategoría*'
    }
  }

  Describe 'Get-AuditPolicyBackupLines' {
    BeforeEach {
      $script:TempFolder = Join-Path $TestDrive 'AuditTemp'
      New-Item -Path $script:TempFolder -ItemType Directory -Force | Out-Null
      $script:WinEnsTestAuditpol = @{ Bytes = $null; ExitCode = 0; Arguments = $null; File = $null }
      Mock auditpol.exe {
        $script:WinEnsTestAuditpol.Arguments = @($args)
        $fileArgument = @($args | Where-Object { "$_" -like '/file:*' }) | Select-Object -First 1
        if ($fileArgument) { $script:WinEnsTestAuditpol.File = "$fileArgument".Substring(6) }
        if ($fileArgument -and $null -ne $script:WinEnsTestAuditpol.Bytes) {
          [System.IO.File]::WriteAllBytes($script:WinEnsTestAuditpol.File, $script:WinEnsTestAuditpol.Bytes)
        }
        # $LASTEXITCODE is global; Set-Variable avoids a $global: reference (PSAvoidGlobalVars)
        Set-Variable -Name LASTEXITCODE -Scope Global -Value $script:WinEnsTestAuditpol.ExitCode
      }
    }

    AfterEach {
      Remove-Item -LiteralPath (Join-Path $TestDrive 'AuditTemp') -Recurse -Force -ErrorAction SilentlyContinue
    }

    It 'writes the backup to the temporary folder and removes it afterwards' {
      $script:WinEnsTestAuditpol.Bytes = ConvertTo-TestAuditBytes -Lines (Get-TestAuditCsvEnglish) -Encoding 'Utf8'
      $lines = Get-AuditPolicyBackupLines
      @($lines).Count | Should -Be 8
      $script:WinEnsTestAuditpol.Arguments[0] | Should -Be '/backup'
      $script:WinEnsTestAuditpol.File | Should -BeLike "$($script:TempFolder)\*.csv"
      Test-Path -LiteralPath $script:WinEnsTestAuditpol.File | Should -BeFalse
      Get-ChildItem -LiteralPath $script:TempFolder | Should -BeNullOrEmpty
    }

    It 'reads a file written as <Encoding>' -ForEach @(
      @{ Encoding = 'Utf16Bom' }
      @{ Encoding = 'Utf16' }
      @{ Encoding = 'Utf8Bom' }
      @{ Encoding = 'Utf8' }
    ) {
      $script:WinEnsTestAuditpol.Bytes = ConvertTo-TestAuditBytes -Lines (Get-TestAuditCsvSpanish) -Encoding $Encoding
      $lines = Get-AuditPolicyBackupLines
      $parsed = ConvertFrom-AuditPolicyBackupLines -Lines $lines
      $parsed.Settings.Count | Should -Be 4
      $parsed.Settings['{0CCE923F-69AE-11D9-BED3-505054503030}'] | Should -Be 1
      $parsed.Settings['{0CCE9216-69AE-11D9-BED3-505054503030}'] | Should -Be 0
    }

    It 'throws when auditpol fails and removes the file' {
      $script:WinEnsTestAuditpol.Bytes = ConvertTo-TestAuditBytes -Lines (Get-TestAuditCsvEnglish) -Encoding 'Utf8'
      $script:WinEnsTestAuditpol.ExitCode = 5
      { Get-AuditPolicyBackupLines } | Should -Throw '*código 5*'
      Get-ChildItem -LiteralPath $script:TempFolder | Should -BeNullOrEmpty
    }

    It 'throws when auditpol writes no file' {
      { Get-AuditPolicyBackupLines } | Should -Throw '*auditpol /backup*'
    }
  }

  Describe 'Set-AuditSubcategorySetting' {
    BeforeEach {
      $script:WinEnsTestAuditpol = @{ ExitCode = 0; Arguments = $null }
      Mock auditpol.exe {
        $script:WinEnsTestAuditpol.Arguments = @($args)
        Set-Variable -Name LASTEXITCODE -Scope Global -Value $script:WinEnsTestAuditpol.ExitCode
      }
    }

    It 'writes the setting <Number> with <SuccessArgument> and <FailureArgument>' -ForEach @(
      @{ Number = 0; SuccessArgument = '/success:disable'; FailureArgument = '/failure:disable' }
      @{ Number = 1; SuccessArgument = '/success:enable'; FailureArgument = '/failure:disable' }
      @{ Number = 2; SuccessArgument = '/success:disable'; FailureArgument = '/failure:enable' }
      @{ Number = 3; SuccessArgument = '/success:enable'; FailureArgument = '/failure:enable' }
    ) {
      Set-AuditSubcategoryNumber -Guid '{0CCE923F-69AE-11D9-BED3-505054503030}' -Number $Number
      $script:WinEnsTestAuditpol.Arguments | Should -Be @('/set', '/subcategory:{0CCE923F-69AE-11D9-BED3-505054503030}', $SuccessArgument, $FailureArgument)
    }

    It 'never passes a GUID that is not valid to auditpol' {
      { Set-AuditSubcategorySetting -Guid '{0CCE923F-69AE-11D9-BED3-505054503030} /remove' -Success $true -Failure $true } | Should -Throw '*no es válido*'
      Should -Invoke auditpol.exe -Times 0 -Exactly
    }

    It 'clears the cached read after a change' {
      $script:AuditPolicyLines = @('cached')
      Set-AuditSubcategorySetting -Guid '{0CCE923F-69AE-11D9-BED3-505054503030}' -Success $true -Failure $false
      $script:AuditPolicyLines | Should -BeNullOrEmpty
    }

    It 'throws when auditpol fails and clears the cached read' {
      $script:AuditPolicyLines = @('cached')
      $script:WinEnsTestAuditpol.ExitCode = 87
      { Set-AuditSubcategorySetting -Guid '{0CCE923F-69AE-11D9-BED3-505054503030}' -Success $true -Failure $false } | Should -Throw '*código 87*'
      $script:AuditPolicyLines | Should -BeNullOrEmpty
    }
  }

  Describe 'Invoke-AuditSubcategoryPolicy' {
    BeforeEach {
      $script:WinEnsTestAuditLines = Get-TestAuditCsvEnglish
      # Whether the simulated system keeps the value written by 'auditpol /set'
      $script:WinEnsTestAuditApply = $true
      $script:WinEnsTestAuditCalls = New-Object System.Collections.Generic.List[object]
      Mock Get-AuditPolicyBackupLines { return , $script:WinEnsTestAuditLines }
      Mock Set-AuditSubcategorySetting {
        $number = [int]$Success + 2 * [int]$Failure
        $script:WinEnsTestAuditCalls.Add([PSCustomObject]@{ Guid = $Guid; Number = $number })
        if ($script:WinEnsTestAuditApply) {
          # The simulated system keeps the new Setting Value of the subcategory
          $script:WinEnsTestAuditLines = [string[]]@(foreach ($line in $script:WinEnsTestAuditLines) {
              if ($line.IndexOf($Guid, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { $line -replace ',\d$', ",$number" } else { $line }
            })
        }
        $script:AuditPolicyLines = $null
      }
    }

    Context 'Initialize and Test' {
      It 'reads the current setting and compares it exactly' {
        $policy = New-TestAuditPolicy -ExpectedValue 'Success'
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize'
        $policy.Initialized | Should -BeTrue
        $policy.IsValid | Should -BeTrue
        $policy.CurrentValue | Should -Be 'Success'
        $policy.RawCurrentValue | Should -Be 1
      }

      It 'does not accept more auditing than expected' {
        $policy = New-TestAuditPolicy -Guid '{0CCE9237-69AE-11D9-BED3-505054503030}' -ExpectedValue 'Success'
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize'
        $policy.IsValid | Should -BeFalse
        $policy.CurrentValue | Should -Be 'SuccessAndFailure'
      }

      It 'reads auditpol once for several policies and again after a change' {
        $first = New-TestAuditPolicy -ExpectedValue 'SuccessAndFailure'
        $second = New-TestAuditPolicy -Name 'Audit_Logoff' -Guid '{0CCE9216-69AE-11D9-BED3-505054503030}' -ExpectedValue 'Success'
        Invoke-TestAuditAction -PolicyMeta $first -Action 'Initialize'
        Invoke-TestAuditAction -PolicyMeta $second -Action 'Initialize'
        Should -Invoke Get-AuditPolicyBackupLines -Times 1 -Exactly
        Invoke-TestAuditAction -PolicyMeta $first -Action 'Set'
        Invoke-TestAuditAction -PolicyMeta $second -Action 'Initialize'
        Should -Invoke Get-AuditPolicyBackupLines -Times 2 -Exactly
      }

      It 'shows the expected and current settings in Spanish' {
        $policy = New-TestAuditPolicy -ExpectedValue 'SuccessAndFailure'
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize'
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Test'
        Should -Invoke Show-TableRow -Times 1 -Exactly -ParameterFilter { $ExpectedValue -eq 'Aciertos y errores' -and $CurrentValue -eq 'Aciertos' -and -not $ValidValue }
      }

      It 'does not apply to a subcategory that this system does not have' {
        $policy = New-TestAuditPolicy -Guid '{0CCE9999-69AE-11D9-BED3-505054503030}'
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize'
        $policy.Initialized | Should -BeTrue
        $policy.IsValid | Should -BeFalse
        $policy.NotApplicable | Should -BeLike '*{0CCE9999-69AE-11D9-BED3-505054503030}*'
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Set'
        Should -Invoke Set-AuditSubcategorySetting -Times 0 -Exactly
      }

      It 'keeps another reason why the policy does not apply' {
        $policy = New-TestAuditPolicy -Guid '{0CCE9999-69AE-11D9-BED3-505054503030}'
        $policy.NotApplicable = 'Solo en controladores de dominio'
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize'
        $policy.NotApplicable | Should -Be 'Solo en controladores de dominio'
      }

      It 'stops when the auditpol file holds no subcategory' {
        $script:WinEnsTestAuditLines = @('Nombre de equipo,Destino de directiva,Subcategoría,GUID de subcategoría,Configuración de inclusión,Configuración de exclusión,Valor de configuración')
        $policy = New-TestAuditPolicy
        { Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize' } | Should -Throw '*Exit-WithError*ninguna subcategoría*'
        $policy.Initialized | Should -BeFalse
      }

      It 'stops when auditpol cannot be run' {
        Mock Get-AuditPolicyBackupLines { throw 'auditpol /backup ha terminado con el código 5.' }
        $policy = New-TestAuditPolicy
        { Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize' } | Should -Throw '*Exit-WithError*código 5*'
        $policy.Initialized | Should -BeFalse
      }

      It 'stops when the line of the subcategory has no valid value' {
        $script:WinEnsTestAuditLines = @('PC-TEST,System,Audit Credential Validation,{0cce923f-69ae-11d9-bed3-505054503030},Success,,9')
        $policy = New-TestAuditPolicy
        { Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize' } | Should -Throw '*Exit-WithError*valor válido*'
      }

      It 'stops when the expected value is not valid' {
        $policy = New-TestAuditPolicy -ExpectedValue 'Both'
        { Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize' } | Should -Throw '*Exit-WithError*Both*'
        Should -Invoke Get-AuditPolicyBackupLines -Times 0 -Exactly
      }

      It 'refuses every other action before Initialize' {
        $policy = New-TestAuditPolicy
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Set'
        Should -Invoke Set-AuditSubcategorySetting -Times 0 -Exactly
        Should -Invoke Show-Warning -Times 1 -Exactly -ParameterFilter { $Message -like '*no ha sido inicializada*' }
      }
    }

    Context 'Set and Assert' {
      It 'writes the expected setting' {
        $policy = New-TestAuditPolicy -ExpectedValue 'SuccessAndFailure'
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize'
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Set'
        Should -Invoke Set-AuditSubcategorySetting -Times 1 -Exactly -ParameterFilter {
          $Guid -eq '{0CCE923F-69AE-11D9-BED3-505054503030}' -and $Success -eq $true -and $Failure -eq $true
        }
      }

      It 'writes the alternative value of an exception (NoAuditing)' {
        $policy = New-TestAuditPolicy -ExpectedValue 'NoAuditing'
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize'
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Set'
        Should -Invoke Set-AuditSubcategorySetting -Times 1 -Exactly -ParameterFilter { $Success -eq $false -and $Failure -eq $false }
      }

      It 'does nothing when the policy already complies' {
        $policy = New-TestAuditPolicy -ExpectedValue 'Success'
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize'
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Set'
        Should -Invoke Set-AuditSubcategorySetting -Times 0 -Exactly
      }

      It 'stops when auditpol /set fails' {
        Mock Set-AuditSubcategorySetting { throw 'auditpol /set ha terminado con el código 87.' }
        $policy = New-TestAuditPolicy
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize'
        { Invoke-TestAuditAction -PolicyMeta $policy -Action 'Set' } | Should -Throw '*Exit-WithError*código 87*'
      }

      It 'validates without retrying when the change was kept' {
        $policy = New-TestAuditPolicy
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize'
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Set'
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Assert'
        $policy.IsValid | Should -BeTrue
        $script:AnyPolicyNotValidated | Should -BeFalse
        $script:WinEnsTestAuditCalls.Count | Should -Be 1
      }

      It 'retries when the change was not kept' {
        $script:WinEnsTestAuditApply = $false
        $policy = New-TestAuditPolicy
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize'
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Set'
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Assert'
        $script:AnyPolicyNotValidated | Should -BeTrue
        $script:WinEnsTestAuditCalls.Count | Should -Be 2
      }
    }

    Context 'Backup and Restore' {
      BeforeEach {
        # Backup taken with Credential Validation = 1 (Success); the profile then sets 3
        $script:WinEnsTestAuditBackup = [ordered]@{}
        $applied = New-TestAuditPolicy -ExpectedValue 'SuccessAndFailure'
        Invoke-TestAuditAction -PolicyMeta $applied -Action 'Initialize'
        Invoke-TestAuditAction -PolicyMeta $applied -Backup $script:WinEnsTestAuditBackup -Action 'Backup'
        Invoke-TestAuditAction -PolicyMeta $applied -Action 'Set'
        $script:WinEnsTestAuditCalls.Clear()
        $script:Info = [PSCustomObject]@{ Action = 'Restore'; ManualActions = @() }
      }

      It 'saves an entry of format 3 with the number and the GUID' {
        $entry = $script:WinEnsTestAuditBackup['Audit_CredentialValidation']
        $entry.WinEnsBackupEntry | Should -Be 3
        $entry.Exists | Should -BeTrue
        $entry.Value | Should -Be 1
        $entry.Value | Should -BeOfType [int]
        $entry.SubcategoryGuid | Should -Be '{0CCE923F-69AE-11D9-BED3-505054503030}'
      }

      It 'saves the backup file of the group' {
        $backup = [ordered]@{}
        # Another name than the policy backed up by BeforeEach, so that only this call is counted
        $policy = New-TestAuditPolicy -Name 'Audit_CredentialValidationCopy'
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize'
        Invoke-TestAuditAction -PolicyMeta $policy -Backup $backup -Action 'Backup'
        $backup['Audit_CredentialValidationCopy'].Value | Should -Be 3
        Should -Invoke Save-Backup -Times 1 -Exactly -ParameterFilter { $GroupName -eq 'TEST' -and $PolicyName -eq 'Audit_CredentialValidationCopy' }
      }

      It 'restores the saved setting after a JSON round trip' {
        $loaded = ConvertTo-HashtableRecursive ($script:WinEnsTestAuditBackup | ConvertTo-Json -Depth 10 | ConvertFrom-Json)
        $policy = New-TestAuditPolicy -ExpectedValue 'SuccessAndFailure'
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize'
        $policy.RawCurrentValue | Should -Be 3
        Invoke-TestAuditAction -PolicyMeta $policy -Backup $loaded -Action 'RestorePending'
        $policy.RestorePending | Should -BeTrue
        Invoke-TestAuditAction -PolicyMeta $policy -Backup $loaded -Action 'Restore'
        $script:WinEnsTestAuditCalls.Count | Should -Be 1
        $script:WinEnsTestAuditCalls[0].Number | Should -Be 1
        $script:Info.AppliedChanges | Should -Be 1
        Invoke-TestAuditAction -PolicyMeta $policy -Backup $loaded -Action 'Assert'
        $script:AnyPolicyNotValidated | Should -BeFalse
        $policy.RawCurrentValue | Should -Be 1
      }

      It 'retries the restore when the value was not kept' {
        $script:WinEnsTestAuditApply = $false
        $policy = New-TestAuditPolicy
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize'
        Invoke-TestAuditAction -PolicyMeta $policy -Backup $script:WinEnsTestAuditBackup -Action 'Restore'
        Invoke-TestAuditAction -PolicyMeta $policy -Backup $script:WinEnsTestAuditBackup -Action 'Assert'
        $script:AnyPolicyNotValidated | Should -BeTrue
        $script:WinEnsTestAuditCalls.Count | Should -Be 2
      }

      It 'does nothing when the policy already has the saved setting' {
        $script:WinEnsTestAuditLines = Get-TestAuditCsvEnglish
        $policy = New-TestAuditPolicy
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize'
        Invoke-TestAuditAction -PolicyMeta $policy -Backup $script:WinEnsTestAuditBackup -Action 'RestorePending'
        $policy.RestorePending | Should -BeFalse
        $policy.RestoreUnavailable | Should -BeFalse
        Invoke-TestAuditAction -PolicyMeta $policy -Backup $script:WinEnsTestAuditBackup -Action 'Restore'
        $script:WinEnsTestAuditCalls.Count | Should -Be 0
      }

      It 'does not restore a backup of another subcategory' {
        $script:WinEnsTestAuditBackup['Audit_CredentialValidation']['SubcategoryGuid'] = '{0CCE9216-69AE-11D9-BED3-505054503030}'
        $policy = New-TestAuditPolicy
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize'
        Invoke-TestAuditAction -PolicyMeta $policy -Backup $script:WinEnsTestAuditBackup -Action 'RestorePending'
        $policy.RestorePending | Should -BeFalse
        $policy.RestoreUnavailable | Should -BeTrue
        Invoke-TestAuditAction -PolicyMeta $policy -Backup $script:WinEnsTestAuditBackup -Action 'Restore'
        $script:WinEnsTestAuditCalls.Count | Should -Be 0
        @($script:Info.ManualActions | Where-Object { $_.Reason -like '*subcategoría de auditoría distinta*' }).Count | Should -Be 1
      }

      It 'does not restore a subcategory that the system no longer has' {
        $script:WinEnsTestAuditLines = @($script:WinEnsTestAuditLines | Where-Object { $_ -notlike '*0cce923f*' })
        $policy = New-TestAuditPolicy
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize'
        Invoke-TestAuditAction -PolicyMeta $policy -Backup $script:WinEnsTestAuditBackup -Action 'RestorePending'
        $policy.RestoreUnavailable | Should -BeTrue
        Invoke-TestAuditAction -PolicyMeta $policy -Backup $script:WinEnsTestAuditBackup -Action 'Restore'
        $script:WinEnsTestAuditCalls.Count | Should -Be 0
      }

      It 'refuses an entry with <Problem>' -ForEach @(
        @{ Problem = 'a value out of range'; Field = 'Value'; NewValue = 5 }
        @{ Problem = 'a value that is not a number'; Field = 'Value'; NewValue = 'x' }
        @{ Problem = 'no value'; Field = 'Value'; NewValue = $null }
        @{ Problem = 'a setting name instead of its number'; Field = 'Value'; NewValue = 'Success' }
        @{ Problem = 'Exists set to false'; Field = 'Exists'; NewValue = $false }
        @{ Problem = 'a GUID that is not valid'; Field = 'SubcategoryGuid'; NewValue = '{0CCE923F} /remove' }
        @{ Problem = 'no format marker'; Field = 'WinEnsBackupEntry'; NewValue = $null }
      ) {
        $script:WinEnsTestAuditBackup['Audit_CredentialValidation'][$Field] = $NewValue
        $policy = New-TestAuditPolicy
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize'
        Invoke-TestAuditAction -PolicyMeta $policy -Backup $script:WinEnsTestAuditBackup -Action 'RestorePending'
        $policy.RestorePending | Should -BeTrue
        { Invoke-TestAuditAction -PolicyMeta $policy -Backup $script:WinEnsTestAuditBackup -Action 'Restore' } | Should -Throw '*Exit-WithError*copia de respaldo*'
        $script:WinEnsTestAuditCalls.Count | Should -Be 0
        # The validation does not retry an entry that cannot be restored
        Invoke-TestAuditAction -PolicyMeta $policy -Backup $script:WinEnsTestAuditBackup -Action 'Assert'
        $script:AnyPolicyNotValidated | Should -BeFalse
      }

      It 'refuses a plain value instead of an entry' {
        $policy = New-TestAuditPolicy
        Invoke-TestAuditAction -PolicyMeta $policy -Action 'Initialize'
        { Invoke-TestAuditAction -PolicyMeta $policy -Backup ([ordered]@{ Audit_CredentialValidation = 1 }) -Action 'Restore' } | Should -Throw '*Exit-WithError*'
        $script:WinEnsTestAuditCalls.Count | Should -Be 0
      }
    }
  }
}
}
