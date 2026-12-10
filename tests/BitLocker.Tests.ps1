###############################################################################
# BitLocker.Tests.ps1
# Pester 5+ tests for the Custom policy BitLocker_OSVolume (group MP_SI_2).
# The WMI calls of the policy, the TPM cmdlet, Read-Host and the host output are mocked:
# nothing is read from or changed on the computer. The recovery password and
# the PIN must never reach the log, the backups, the manual actions or the
# metadata of the policy.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery { . (Join-Path $PSScriptRoot 'TestHelpers.ps1'); Import-WinEnsForTest }

InModuleScope WinEns {
  Describe 'BitLocker_OSVolume' {
    BeforeAll {
      Reset-WinEnsState

      # Stubs for commands that may not exist on every computer (Pester can only mock existing commands)
      foreach ($name in @('Get-Tpm')) {
        if (-not (Get-Command -Name $name -ErrorAction SilentlyContinue)) {
          Set-Item -Path "Function:\global:$name" -Value { param([Parameter(ValueFromRemainingArguments = $true)]$Rest) }
        }
      }

      # The policy is dot-sourced in the scope of the module, as Invoke-Group does
      . (Join-Path (Get-WinEnsRoot) 'Policies\MP_SI_2\BitLocker_OSVolume.ps1')
      $PolicyInfo = [PSCustomObject]@{ Name = 'BitLocker_OSVolume' }
      # The real WMI functions, kept before they are mocked: the context 'WMI calls' runs them against a fake CIM session
      $Script:RealBitLocker = @{}
      foreach ($name in @('Get-BitLockerVolumeInfo', 'Add-BitLockerRecoveryProtector', 'Get-BitLockerRecoveryPassword', 'Remove-BitLockerProtector', 'Enable-BitLockerOsVolume')) {
        $Script:RealBitLocker[$name] = (Get-Item -LiteralPath "Function:\$name").ScriptBlock
      }
      $GroupName = 'MP_SI_2'
      # Distinctive values: they must only appear in the recovery file (password) and in the SecureString (PIN)
      $Script:TestRecoveryPassword = '314159-265358-979323-846264-338327-950288-419716-939937'
      $Script:TestStartupPin = 'Pin-Prueba-2718'
      $Script:RecoveryProtectorId = '{AAAAAAAA-1111-2222-3333-444444444444}'

      # Builds a SecureString from a test text, character by character
      $Script:NewTestSecret = {
        param([string]$Text)
        $secure = New-Object System.Security.SecureString
        foreach ($character in $Text.ToCharArray()) { $secure.AppendChar($character) }
        $secure
      }
    }

    AfterAll {
      # Module variables are reset, never removed (StrictMode throws when a removed variable is read)
      $script:Info = $null
      $script:Config = $null
    }

    BeforeEach {
      $script:Info = [PSCustomObject]@{ Action = 'Set'; Interactive = $true; WhatIf = $false; ManualActions = @() }
      $script:Config = @{ BitLockerUsedSpaceOnly = $false; BitLockerRecoveryFolder = '' }
      $PolicyMeta.SetOutcomeReason = $null
      $PolicyMeta.SetAttempted = $false
      $PolicyMeta.RecoveryFile = $null
      $PolicyMeta.PSObject.Properties.Remove('PendingReboot')
      $PolicyMeta.PSObject.Properties.Remove('RestoreUnavailable')
      $PolicyMeta.PSObject.Properties.Remove('RestoreUnavailableReason')

      $Script:TestVolume = [PSCustomObject]@{
        MountPoint           = 'C:'
        VolumeStatus         = 'FullyDecrypted'
        ProtectionStatus     = 'Off'
        EncryptionMethod     = 'None'
        EncryptionPercentage = 0
        KeyProtector         = New-Object System.Collections.Generic.List[object]
      }
      # Everything the tool logs, shows in its tables, saves in a backup or reports as a manual action
      $Script:Recorded = New-Object System.Collections.Generic.List[string]
      $Script:HostLines = New-Object System.Collections.Generic.List[string]
      $Script:Prompts = New-Object System.Collections.Generic.List[string]
      $Script:Answers = New-Object System.Collections.Queue
      $Script:RemovedProtectors = New-Object System.Collections.Generic.List[string]
      $Script:FakeHostUI = New-Object PSObject
      $Script:FakeHostUI | Add-Member -MemberType ScriptMethod -Name WriteLine -Value { param($Text) $Script:HostLines.Add("$Text") }

      Mock Get-BitLockerOsMountPoint { 'C:' }
      # No real CIM session is ever opened (the context 'WMI calls' replaces it with a fake one)
      Mock New-BitLockerCimSession { throw 'No se debe abrir una sesión CIM real en las pruebas' }
      Mock Get-BitLockerVolumeInfo { $Script:TestVolume }
      Mock Add-BitLockerRecoveryProtector {
        $Script:TestVolume.KeyProtector.Add([PSCustomObject]@{ KeyProtectorId = $Script:RecoveryProtectorId; KeyProtectorType = 'RecoveryPassword' })
        $Script:RecoveryProtectorId
      }
      Mock Get-BitLockerRecoveryPassword { $Script:TestRecoveryPassword }
      Mock Remove-BitLockerProtector { $Script:RemovedProtectors.Add("$ProtectorId") }
      Mock Get-Tpm { [PSCustomObject]@{ TpmPresent = $true; TpmReady = $true } }
      Mock Get-BitLockerFvePolicyValue {
        switch ($Name) {
          'UseAdvancedStartup' { 1 }
          'UseTPMPIN' { 1 }
          'UseEnhancedPin' { 1 }
          'MinimumPIN' { 8 }
        }
      }
      Mock Test-BitLockerTranscriptionEnabled { $false }
      $Script:EnabledPin = $null
      Mock Enable-BitLockerOsVolume {
        $Script:EnabledPin = [System.Net.NetworkCredential]::new('', $Pin).Password
        $Script:TestVolume.KeyProtector.Add([PSCustomObject]@{ KeyProtectorId = '{BBBBBBBB-1111-2222-3333-444444444444}'; KeyProtectorType = 'TpmPin' })
      }
      Mock Get-BitLockerHostUI { $Script:FakeHostUI }
      Mock Read-Host {
        $Script:Prompts.Add("$Prompt")
        if ($Script:Answers.Count -eq 0) { throw "Pregunta inesperada: $Prompt" }
        $Script:Answers.Dequeue()
      }
      Mock Show-Info { $Script:Recorded.Add("$Message") }
      Mock Show-Warning { $Script:Recorded.Add("$Message") }
      Mock Show-Success { $Script:Recorded.Add("$Message") }
      Mock Show-Error { $Script:Recorded.Add("$Message") }
      Mock Show-TableRow { $Script:Recorded.Add("$ExpectedValue | $CurrentValue") }
      Mock Add-ManualAction { $Script:Recorded.Add("$Reason") }
      # The backup itself is checked in the tests (variable $Backup)
      Mock Save-Backup { $Script:Recorded.Add("Save-Backup $GroupName $PolicyName") }
      Mock Save-GlobalInfo { }
      Mock Write-Host { $Script:Recorded.Add("$Object") }

      $Script:RecoveryFolder = Join-Path $TestDrive 'usb'
      New-Item -Path $Script:RecoveryFolder -ItemType Directory -Force | Out-Null
    }

    AfterEach {
      if (Test-Path -LiteralPath $Script:RecoveryFolder) { Remove-Item -LiteralPath $Script:RecoveryFolder -Recurse -Force }
    }

    Context 'Check' {
      It 'complies with protection on, XTS-AES 256 and a TPM+PIN protector' {
        $Script:TestVolume.VolumeStatus = 'FullyEncrypted'
        $Script:TestVolume.ProtectionStatus = 'On'
        $Script:TestVolume.EncryptionMethod = 'XtsAes256'
        $Script:TestVolume.EncryptionPercentage = 100
        $Script:TestVolume.KeyProtector.Add([PSCustomObject]@{ KeyProtectorId = '{1}'; KeyProtectorType = 'TpmPin' })
        $Script:TestVolume.KeyProtector.Add([PSCustomObject]@{ KeyProtectorId = '{2}'; KeyProtectorType = 'RecoveryPassword' })
        Initialize-Policy
        $PolicyMeta.IsValid | Should -BeTrue
        $PolicyMeta.RequiresManualAction | Should -BeFalse
        ($PolicyMeta | ConvertTo-Json -Depth 10) | Should -Not -Match ([regex]::Escape($Script:TestRecoveryPassword))
      }

      It 'does not comply with a TPM protector without PIN, and reports how to add one' {
        $Script:TestVolume.VolumeStatus = 'FullyEncrypted'
        $Script:TestVolume.ProtectionStatus = 'On'
        $Script:TestVolume.EncryptionMethod = 'XtsAes256'
        $Script:TestVolume.KeyProtector.Add([PSCustomObject]@{ KeyProtectorId = '{1}'; KeyProtectorType = 'Tpm' })
        Initialize-Policy
        $PolicyMeta.State | Should -Be 'MissingPin'
        $PolicyMeta.ManualActionOnly | Should -BeTrue
        $PolicyMeta.ManualActionReason | Should -Match 'manage-bde -protectors -add C: -TPMAndPIN'
      }

      It 'never re-encrypts a volume encrypted with another method' {
        $Script:TestVolume.VolumeStatus = 'FullyEncrypted'
        $Script:TestVolume.ProtectionStatus = 'On'
        $Script:TestVolume.EncryptionMethod = 'Aes128'
        Initialize-Policy
        $PolicyMeta.State | Should -Be 'OtherMethod'
        $PolicyMeta.ManualActionOnly | Should -BeTrue
        Set-Policy
        Should -Invoke Add-BitLockerRecoveryProtector -Times 0 -Exactly
        Should -Invoke Enable-BitLockerOsVolume -Times 0 -Exactly
        Should -Invoke Read-Host -Times 0 -Exactly
      }

      It 'reports an encryption in progress with the integer part of its percentage' {
        $Script:TestVolume.VolumeStatus = 'EncryptionInProgress'
        $Script:TestVolume.EncryptionMethod = 'XtsAes256'
        $Script:TestVolume.EncryptionPercentage = 47.6
        $Script:TestVolume.KeyProtector.Add([PSCustomObject]@{ KeyProtectorId = '{1}'; KeyProtectorType = 'TpmPin' })
        Initialize-Policy
        $PolicyMeta.State | Should -Be 'InProgress'
        $PolicyMeta.EncryptionPercentage | Should -Be 47
        $PolicyMeta.CurrentValue | Should -Match '47 %'
        $PolicyMeta.RequiresManualAction | Should -BeTrue
      }

      It 'reports a manual action, without throwing, when the volume cannot be read' {
        Mock Get-BitLockerVolumeInfo { throw 'Acceso denegado' }
        { Initialize-Policy } | Should -Not -Throw
        $PolicyMeta.State | Should -Be 'Unavailable'
        $PolicyMeta.IsValid | Should -BeFalse
        $PolicyMeta.ManualActionReason | Should -Match 'Acceso denegado'
      }

      It 'shows the expected and current values in the table' {
        Initialize-Policy
        Test-Policy
        Should -Invoke Show-TableRow -Times 1 -Exactly -ParameterFilter { $ExpectedValue -match 'XtsAes256' -and $CurrentValue -match 'sin cifrar' }
      }
    }

    Context 'Plan' {
      It 'plans the encryption of a decrypted volume only in an interactive execution with a TPM' {
        Initialize-Policy
        $PolicyMeta.State | Should -Be 'NotEncrypted'
        $PolicyMeta.ManualActionOnly | Should -BeFalse
        $PolicyMeta.SetNotice | Should -Match 'PIN de arranque'
      }

      It 'is only a manual action in a non-interactive execution, and never asks anything' {
        $script:Info.Interactive = $false
        Initialize-Policy
        $PolicyMeta.ManualActionOnly | Should -BeTrue
        $PolicyMeta.ManualActionReason | Should -Match 'interactiva'
        Set-Policy
        Should -Invoke Read-Host -Times 0 -Exactly
        Should -Invoke Add-BitLockerRecoveryProtector -Times 0 -Exactly
      }

      It 'is only a manual action in a simulation, and never asks anything' {
        $script:Info.WhatIf = $true
        Initialize-Policy
        $PolicyMeta.ManualActionOnly | Should -BeTrue
        Set-Policy
        Should -Invoke Read-Host -Times 0 -Exactly
        Should -Invoke Enable-BitLockerOsVolume -Times 0 -Exactly
      }

      It 'is only a manual action without a ready TPM' {
        Mock Get-Tpm { [PSCustomObject]@{ TpmPresent = $true; TpmReady = $false } }
        Initialize-Policy
        $PolicyMeta.ManualActionOnly | Should -BeTrue
        $PolicyMeta.ManualActionReason | Should -Match 'TPM'
        Set-Policy
        Should -Invoke Read-Host -Times 0 -Exactly
      }

      It 'is only a manual action, without throwing, when the TPM cannot be read' {
        Mock Get-Tpm { throw 'Acceso denegado al TPM' }
        $tpm = Get-BitLockerTpmState
        $tpm.Ready | Should -BeFalse
        $tpm.Error | Should -Match 'Acceso denegado'
        Initialize-Policy
        $PolicyMeta.ManualActionReason | Should -Match 'Acceso denegado al TPM'
      }
    }

    Context 'Set' {
      BeforeEach {
        # TestDrive is inside the temporary folder, which the real question refuses (see the context 'Recovery folder')
        Mock Read-BitLockerRecoveryFolder { $Script:RecoveryFolder }
      }

      It 'encrypts with a TPM+PIN protector after saving the recovery password, which never reaches the log, the backup or the metadata' {
        $Script:Answers.Enqueue('S')
        $Script:Answers.Enqueue((& $Script:NewTestSecret $Script:TestStartupPin))
        $Script:Answers.Enqueue((& $Script:NewTestSecret $Script:TestStartupPin))
        $Script:Answers.Enqueue('')
        Initialize-Policy
        $Backup = @{}
        Backup-Policy
        Set-Policy

        Should -Invoke Add-BitLockerRecoveryProtector -Times 1 -Exactly
        Should -Invoke Enable-BitLockerOsVolume -Times 1 -Exactly -ParameterFilter { $MountPoint -eq 'C:' -and $UsedSpaceOnly -eq $false }
        # Read inside the mock: Set-Policy disposes the PIN when it ends
        $Script:EnabledPin | Should -BeExactly $Script:TestStartupPin
        # The recovery password is in the file the operator chose, and shown once on screen
        $file = $PolicyMeta.RecoveryFile
        $file | Should -BeLike "$($Script:RecoveryFolder)*"
        (Get-Content -LiteralPath $file -Raw -Encoding UTF8) | Should -Match ([regex]::Escape($Script:TestRecoveryPassword))
        @($Script:HostLines | Where-Object { $_ -match [regex]::Escape($Script:TestRecoveryPassword) }).Count | Should -Be 1
        $PolicyMeta.PendingReboot | Should -BeTrue

        # After the restart the encryption starts: the engine reports a manual action (restart and type the PIN)
        Assert-Policy | Should -BeFalse
        $PolicyMeta.State | Should -Be 'PendingActivation'
        $PolicyMeta.RequiresManualAction | Should -BeTrue
        $PolicyMeta.ManualActionReason | Should -Match 'reinicia'

        foreach ($secret in @($Script:TestRecoveryPassword, $Script:TestStartupPin)) {
          $pattern = [regex]::Escape($secret)
          @($Script:Recorded | Where-Object { $_ -match $pattern }) | Should -BeNullOrEmpty
          @($Script:Prompts | Where-Object { $_ -match $pattern }) | Should -BeNullOrEmpty
          ($PolicyMeta | ConvertTo-Json -Depth 10) | Should -Not -Match $pattern
          ($Backup | ConvertTo-Json -Depth 10) | Should -Not -Match $pattern
          ($script:Info | ConvertTo-Json -Depth 10) | Should -Not -Match $pattern
        }
        # The PIN is never written anywhere
        (Get-Content -LiteralPath $file -Raw -Encoding UTF8) | Should -Not -Match ([regex]::Escape($Script:TestStartupPin))
      }

      It 'uses the configuration key BitLockerUsedSpaceOnly' {
        $script:Config.BitLockerUsedSpaceOnly = $true
        $Script:Answers.Enqueue('S')
        $Script:Answers.Enqueue((& $Script:NewTestSecret $Script:TestStartupPin))
        $Script:Answers.Enqueue((& $Script:NewTestSecret $Script:TestStartupPin))
        $Script:Answers.Enqueue('')
        Set-Policy
        Should -Invoke Enable-BitLockerOsVolume -Times 1 -Exactly -ParameterFilter { $UsedSpaceOnly -eq $true }
      }

      It 'does not show the recovery password when PowerShell transcription is enabled' {
        Mock Test-BitLockerTranscriptionEnabled { $true }
        $Script:Answers.Enqueue('S')
        $Script:Answers.Enqueue((& $Script:NewTestSecret $Script:TestStartupPin))
        $Script:Answers.Enqueue((& $Script:NewTestSecret $Script:TestStartupPin))
        $Script:Answers.Enqueue('')
        Set-Policy
        @($Script:HostLines | Where-Object { $_ -match [regex]::Escape($Script:TestRecoveryPassword) }) | Should -BeNullOrEmpty
        (Get-Content -LiteralPath $PolicyMeta.RecoveryFile -Raw -Encoding UTF8) | Should -Match ([regex]::Escape($Script:TestRecoveryPassword))
      }

      It 'changes nothing when the operator does not confirm, and never asks again in the same execution' {
        $Script:Answers.Enqueue('N')
        Set-Policy
        Should -Invoke Add-BitLockerRecoveryProtector -Times 0 -Exactly
        $PolicyMeta.SetOutcomeReason | Should -Not -BeNullOrEmpty
        Assert-Policy | Should -BeFalse
        $PolicyMeta.RequiresManualAction | Should -BeTrue
        # Retry of the Assert action of the engine
        Set-Policy
        Should -Invoke Read-Host -Times 1 -Exactly
      }

      It 'never uses the BitLocker module nor a command that module logging would record with a secret' {
        # The BitLocker module passes the recovery passwords to New-Object and the PIN in clear text to Invoke-CimMethod;
        # PowerShell module logging (enabled by the profile for every module) records the parameters of the commands
        $file = Join-Path (Get-WinEnsRoot) 'Policies\MP_SI_2\BitLocker_OSVolume.ps1'
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($file, [ref]$null, [ref]$null)
        $commands = @($ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] }, $true) |
            ForEach-Object { $_.GetCommandName() } | Where-Object { $_ })
        $forbidden = @('Get-BitLockerVolume', 'Add-BitLockerKeyProtector', 'Remove-BitLockerKeyProtector', 'Enable-BitLocker',
          'Disable-BitLocker', 'Resume-BitLocker', 'Suspend-BitLocker', 'Invoke-CimMethod', 'Get-CimInstance', 'Write-Host',
          'Write-Output', 'Set-Content', 'Add-Content', 'Out-File')
        @($commands | Where-Object { $_ -in $forbidden }) | Should -BeNullOrEmpty
      }

      It 'changes nothing after three PIN attempts that do not match' {
        $Script:Answers.Enqueue('S')
        foreach ($attempt in 1..3) {
          $Script:Answers.Enqueue((& $Script:NewTestSecret $Script:TestStartupPin))
          $Script:Answers.Enqueue((& $Script:NewTestSecret 'Otro-PIN-9999'))
        }
        Set-Policy
        Should -Invoke Add-BitLockerRecoveryProtector -Times 0 -Exactly
        Should -Invoke Enable-BitLockerOsVolume -Times 0 -Exactly
        $PolicyMeta.SetOutcomeReason | Should -Match 'PIN'
      }

      It 'refuses letters in the PIN when the enhanced PIN is not allowed' {
        $Script:Answers.Enqueue((& $Script:NewTestSecret 'abcdefgh'))
        $Script:Answers.Enqueue((& $Script:NewTestSecret 'abcdefgh'))
        $Script:Answers.Enqueue((& $Script:NewTestSecret '12345678'))
        $Script:Answers.Enqueue((& $Script:NewTestSecret '12345678'))
        $pin = Read-BitLockerStartupPin -MinimumLength 8 -MaximumLength 20 -EnhancedPin $false
        [System.Net.NetworkCredential]::new('', $pin).Password | Should -Be '12345678'
        Should -Invoke Show-Warning -Times 1 -Exactly -ParameterFilter { $Message -match 'solo admiten números' }
      }

      It 'refuses a PIN shorter than the minimum' {
        $Script:Answers.Enqueue((& $Script:NewTestSecret 'Corto1'))
        $Script:Answers.Enqueue((& $Script:NewTestSecret 'Corto1'))
        $Script:Answers.Enqueue('')
        Read-BitLockerStartupPin -MinimumLength 8 -MaximumLength 20 -EnhancedPin $true | Should -BeNullOrEmpty
      }

      It 'asks nothing when the FVE policies do not allow a startup PIN' {
        Mock Get-BitLockerFvePolicyValue { $null }
        Set-Policy
        Should -Invoke Read-Host -Times 0 -Exactly
        $PolicyMeta.SetOutcomeReason | Should -Match 'UseAdvancedStartup'
      }

      It 'removes the recovery protector and its file when BitLocker cannot be enabled, and never asks again' {
        Mock Enable-BitLockerOsVolume { throw 'TPM no compatible' }
        $Script:Answers.Enqueue('S')
        $Script:Answers.Enqueue((& $Script:NewTestSecret $Script:TestStartupPin))
        $Script:Answers.Enqueue((& $Script:NewTestSecret $Script:TestStartupPin))
        $Script:Answers.Enqueue('')
        { Set-Policy } | Should -Throw '*TPM no compatible*'
        $Script:RemovedProtectors.Count | Should -Be 1
        @(Get-ChildItem -LiteralPath $Script:RecoveryFolder) | Should -BeNullOrEmpty
        $PolicyMeta.RecoveryFile | Should -BeNullOrEmpty
        Assert-Policy | Should -BeFalse
        $PolicyMeta.RequiresManualAction | Should -BeTrue
        Set-Policy
        Should -Invoke Read-Host -Times 4 -Exactly
      }

      It 'removes the recovery protector and its file when the operator cancels before enabling BitLocker' {
        $Script:Answers.Enqueue('S')
        $Script:Answers.Enqueue((& $Script:NewTestSecret $Script:TestStartupPin))
        $Script:Answers.Enqueue((& $Script:NewTestSecret $Script:TestStartupPin))
        $Script:Answers.Enqueue('N')
        Set-Policy
        Should -Invoke Enable-BitLockerOsVolume -Times 0 -Exactly
        $Script:RemovedProtectors.Count | Should -Be 1
        @(Get-ChildItem -LiteralPath $Script:RecoveryFolder) | Should -BeNullOrEmpty
      }

      It 'removes the recovery protector and its file when the execution stops before BitLocker is enabled' {
        # No answer for the last question: Read-Host throws, as when the operator presses Ctrl+C
        $Script:Answers.Enqueue('S')
        $Script:Answers.Enqueue((& $Script:NewTestSecret $Script:TestStartupPin))
        $Script:Answers.Enqueue((& $Script:NewTestSecret $Script:TestStartupPin))
        { Set-Policy } | Should -Throw '*Pregunta inesperada*'
        Should -Invoke Enable-BitLockerOsVolume -Times 0 -Exactly
        $Script:RemovedProtectors | Should -Be @($Script:RecoveryProtectorId)
        @(Get-ChildItem -LiteralPath $Script:RecoveryFolder) | Should -BeNullOrEmpty
        $PolicyMeta.RecoveryFile | Should -BeNullOrEmpty
      }

      It 'keeps the recovery protector and its file when BitLocker is enabled' {
        $Script:Answers.Enqueue('S')
        $Script:Answers.Enqueue((& $Script:NewTestSecret $Script:TestStartupPin))
        $Script:Answers.Enqueue((& $Script:NewTestSecret $Script:TestStartupPin))
        $Script:Answers.Enqueue('')
        Set-Policy
        $Script:RemovedProtectors | Should -BeNullOrEmpty
        @(Get-ChildItem -LiteralPath $Script:RecoveryFolder).Count | Should -Be 1
      }
    }

    Context 'Transcription' {
      It 'detects a transcript started in this session' {
        $transcript = Join-Path $TestDrive 'transcripcion.txt'
        Start-Transcript -LiteralPath $transcript | Out-Null
        try {
          Test-BitLockerTranscriptRunning | Should -BeTrue
        }
        finally {
          Stop-Transcript | Out-Null
        }
      }
    }

    Context 'WMI calls' {
      BeforeAll {
        # CimMethodParametersCollection and CimMethodParameter are real: Windows PowerShell 5.1 needs the assembly loaded
        if (-not ('Microsoft.Management.Infrastructure.CimSession' -as [type])) {
          Add-Type -AssemblyName 'Microsoft.Management.Infrastructure, Version=1.0.0.0, Culture=neutral, PublicKeyToken=31bf3856ad364e35'
        }
      }

      BeforeEach {
        # Every method called on the fake session: { Method; Arguments (name = value) }
        $Script:CimCalls = New-Object System.Collections.Generic.List[object]
        # Return code and output parameters of each method (hashtable name = value)
        $Script:CimCodes = @{}
        $Script:CimOutputs = @{
          GetConversionStatus              = @{ ConversionStatus = [uint32]2; EncryptionPercentage = [uint32]47 }
          GetProtectionStatus              = @{ ProtectionStatus = [uint32]1 }
          GetEncryptionMethod              = @{ EncryptionMethod = [uint32]7 }
          GetKeyProtectors                 = @{ VolumeKeyProtectorID = [string[]]@('{P1}', '{P2}') }
          ProtectKeyWithNumericalPassword  = @{ VolumeKeyProtectorID = $Script:RecoveryProtectorId }
          GetKeyProtectorNumericalPassword = @{ NumericalPassword = $Script:TestRecoveryPassword }
          ProtectKeyWithTPMAndPIN          = @{ VolumeKeyProtectorID = '{PIN}' }
        }
        $Script:CimProtectorTypes = @{ '{P1}' = [uint32]4; '{P2}' = [uint32]3 }
        $Script:FakeCimSession = New-Object PSObject
        $Script:FakeCimSession | Add-Member -MemberType ScriptMethod -Name QueryInstances -Value {
          param($Namespace, $Dialect, $Query)
          $Script:CimCalls.Add([PSCustomObject]@{ Method = 'Query'; Arguments = @{ Namespace = $Namespace; Query = $Query } })
          , @([PSCustomObject]@{ DriveLetter = 'C:' })
        }
        $Script:FakeCimSession | Add-Member -MemberType ScriptMethod -Name InvokeMethod -Value {
          param($Namespace, $Instance, $MethodName, $Parameters)
          $arguments = @{}
          foreach ($parameter in $Parameters) { $arguments["$($parameter.Name)"] = $parameter.Value }
          $Script:CimCalls.Add([PSCustomObject]@{ Method = $MethodName; Arguments = $arguments })
          $code = if ($Script:CimCodes.ContainsKey($MethodName)) { $Script:CimCodes[$MethodName] } else { [uint32]0 }
          $values = if ($MethodName -eq 'GetKeyProtectorType') { @{ KeyProtectorType = $Script:CimProtectorTypes["$($arguments['VolumeKeyProtectorID'])"] } }
          elseif ($Script:CimOutputs.ContainsKey($MethodName)) { $Script:CimOutputs[$MethodName] } else { @{} }
          $out = @(foreach ($name in $values.Keys) { [PSCustomObject]@{ Name = $name; Value = $values[$name] } })
          [PSCustomObject]@{ ReturnValue = [PSCustomObject]@{ Value = $code }; OutParameters = $out }
        }
        $Script:FakeCimSession | Add-Member -MemberType ScriptMethod -Name Dispose -Value { $Script:CimCalls.Add([PSCustomObject]@{ Method = 'Dispose'; Arguments = @{} }) }
        Mock New-BitLockerCimSession { $Script:FakeCimSession }
      }

      It 'reads the state of the volume with the names of Get-BitLockerVolume and no recovery password' {
        $info = & $Script:RealBitLocker['Get-BitLockerVolumeInfo'] -MountPoint 'C:'
        $info.VolumeStatus | Should -Be 'EncryptionInProgress'
        $info.ProtectionStatus | Should -Be 'On'
        $info.EncryptionMethod | Should -Be 'XtsAes256'
        $info.EncryptionPercentage | Should -Be 47
        @($info.KeyProtector | ForEach-Object { $_.KeyProtectorType }) | Should -Be @('TpmPin', 'RecoveryPassword')
        @($Script:CimCalls | Where-Object { $_.Method -eq 'GetKeyProtectorNumericalPassword' }) | Should -BeNullOrEmpty
        ($info | ConvertTo-Json -Depth 5) | Should -Not -Match ([regex]::Escape($Script:TestRecoveryPassword))
        ($Script:CimCalls | Where-Object { $_.Method -eq 'Query' }).Arguments.Namespace | Should -Be 'root\cimv2\Security\MicrosoftVolumeEncryption'
        @($Script:CimCalls | Where-Object { $_.Method -eq 'Dispose' }).Count | Should -Be 1
      }

      It 'maps the codes of Win32_EncryptableVolume' {
        ConvertFrom-BitLockerCimCode -Kind 'ConversionStatus' -Code 0 | Should -Be 'FullyDecrypted'
        ConvertFrom-BitLockerCimCode -Kind 'ProtectionStatus' -Code 0 | Should -Be 'Off'
        ConvertFrom-BitLockerCimCode -Kind 'EncryptionMethod' -Code 6 | Should -Be 'XtsAes128'
        ConvertFrom-BitLockerCimCode -Kind 'KeyProtectorType' -Code 6 | Should -Be 'TpmPinStartupKey'
        ConvertFrom-BitLockerCimCode -Kind 'EncryptionMethod' -Code 99 | Should -Be '99'
        ConvertFrom-BitLockerCimCode -Kind 'EncryptionMethod' -Code $null | Should -Be 'Unknown'
      }

      It 'throws with the code of a method that fails' {
        $Script:CimCodes['GetProtectionStatus'] = [uint32]2150694912
        { & $Script:RealBitLocker['Get-BitLockerVolumeInfo'] -MountPoint 'C:' } | Should -Throw '*GetProtectionStatus*0x80310000*'
        @($Script:CimCalls | Where-Object { $_.Method -eq 'Dispose' }).Count | Should -Be 1
      }

      It 'adds a recovery protector and reads its password without passing a secret to WMI' {
        & $Script:RealBitLocker['Add-BitLockerRecoveryProtector'] -MountPoint 'C:' | Should -Be $Script:RecoveryProtectorId
        & $Script:RealBitLocker['Get-BitLockerRecoveryPassword'] -MountPoint 'C:' -ProtectorId $Script:RecoveryProtectorId | Should -Be $Script:TestRecoveryPassword
        $add = $Script:CimCalls | Where-Object { $_.Method -eq 'ProtectKeyWithNumericalPassword' }
        $add.Arguments.Count | Should -Be 0
        ($Script:CimCalls | Where-Object { $_.Method -eq 'GetKeyProtectorNumericalPassword' }).Arguments['VolumeKeyProtectorID'] | Should -Be $Script:RecoveryProtectorId
      }

      It 'removes a protector by its identifier' {
        & $Script:RealBitLocker['Remove-BitLockerProtector'] -MountPoint 'C:' -ProtectorId '{X}'
        ($Script:CimCalls | Where-Object { $_.Method -eq 'DeleteKeyProtector' }).Arguments['VolumeKeyProtectorID'] | Should -Be '{X}'
      }

      It 'adds the TPM+PIN protector and schedules XTS-AES 256 after the hardware test (<Label>)' -ForEach @(
        @{ Label = 'whole volume'; UsedSpace = $false; Flags = 0 }
        @{ Label = 'used space only'; UsedSpace = $true; Flags = 1 }
      ) {
        & $Script:RealBitLocker['Enable-BitLockerOsVolume'] -MountPoint 'C:' -Pin (& $Script:NewTestSecret $Script:TestStartupPin) -UsedSpaceOnly $UsedSpace
        $methods = @($Script:CimCalls | Where-Object { $_.Method -notin @('Query', 'Dispose') } | ForEach-Object { $_.Method })
        $methods | Should -Be @('ProtectKeyWithTPMAndPIN', 'EncryptAfterHardwareTest')
        ($Script:CimCalls | Where-Object { $_.Method -eq 'ProtectKeyWithTPMAndPIN' }).Arguments['PIN'] | Should -BeExactly $Script:TestStartupPin
        $encrypt = ($Script:CimCalls | Where-Object { $_.Method -eq 'EncryptAfterHardwareTest' }).Arguments
        $encrypt['EncryptionMethod'] | Should -Be 7
        $encrypt['EncryptionFlags'] | Should -Be $Flags
      }

      It 'removes the TPM+PIN protector when the encryption cannot be scheduled' {
        $Script:CimCodes['EncryptAfterHardwareTest'] = [uint32]2150694961
        { & $Script:RealBitLocker['Enable-BitLockerOsVolume'] -MountPoint 'C:' -Pin (& $Script:NewTestSecret $Script:TestStartupPin) -UsedSpaceOnly $false } | Should -Throw '*EncryptAfterHardwareTest*'
        ($Script:CimCalls | Where-Object { $_.Method -eq 'DeleteKeyProtector' }).Arguments['VolumeKeyProtectorID'] | Should -Be '{PIN}'
      }

      It 'does not schedule the encryption when the TPM+PIN protector cannot be added' {
        $Script:CimCodes['ProtectKeyWithTPMAndPIN'] = [uint32]2150694961
        { & $Script:RealBitLocker['Enable-BitLockerOsVolume'] -MountPoint 'C:' -Pin (& $Script:NewTestSecret $Script:TestStartupPin) -UsedSpaceOnly $false } | Should -Throw '*ProtectKeyWithTPMAndPIN*'
        @($Script:CimCalls | Where-Object { $_.Method -eq 'EncryptAfterHardwareTest' }) | Should -BeNullOrEmpty
      }

      It 'removes the new recovery protector when its password cannot be read' {
        $Script:CimCodes['GetKeyProtectorNumericalPassword'] = [uint32]2150694912
        Mock Add-BitLockerRecoveryProtector { $Script:RecoveryProtectorId }
        Mock Get-BitLockerRecoveryPassword { throw 'error de WMI' }
        $thrown = $null
        try { Save-BitLockerRecoveryProtector -MountPoint 'C:' -Folder $Script:RecoveryFolder -Display $true } catch { $thrown = "$_" }
        $thrown | Should -Match 'No se ha cifrado la unidad'
        $Script:RemovedProtectors | Should -Be @($Script:RecoveryProtectorId)
        @(Get-ChildItem -LiteralPath $Script:RecoveryFolder) | Should -BeNullOrEmpty
      }
    }

    Context 'Recovery password file' {
      It 'removes the new protector and throws, without the password, when the file cannot be written' {
        $missing = Join-Path $TestDrive 'no-existe'
        $thrown = $null
        try { Save-BitLockerRecoveryProtector -MountPoint 'C:' -Folder $missing -Display $true } catch { $thrown = "$_" }
        $thrown | Should -Match 'No se ha cifrado la unidad'
        $thrown | Should -Not -Match ([regex]::Escape($Script:TestRecoveryPassword))
        $Script:RemovedProtectors.Count | Should -Be 1
        $Script:HostLines | Should -BeNullOrEmpty
      }

      It 'creates the file with a protected DACL: only SYSTEM, Administrators and the operator, nothing inherited' {
        $saved = Save-BitLockerRecoveryProtector -MountPoint 'C:' -Folder $Script:RecoveryFolder -Display $false
        $acl = Get-Acl -LiteralPath $saved.FilePath
        $acl.AreAccessRulesProtected | Should -BeTrue
        $rules = @($acl.Access)
        @($rules | Where-Object { $_.IsInherited }) | Should -BeNullOrEmpty
        $expected = @('S-1-5-18', 'S-1-5-32-544', [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
        foreach ($rule in $rules) {
          $rule.IdentityReference.Translate([System.Security.Principal.SecurityIdentifier]).Value | Should -BeIn $expected
        }
      }

      It 'creates the file without a DACL on a file system without permissions (FAT, exFAT)' {
        Mock Test-BitLockerAclFileSystem { $false }
        $saved = Save-BitLockerRecoveryProtector -MountPoint 'C:' -Folder $Script:RecoveryFolder -Display $false
        (Get-Content -LiteralPath $saved.FilePath -Raw -Encoding UTF8) | Should -Match ([regex]::Escape($Script:TestRecoveryPassword))
        (Get-Acl -LiteralPath $saved.FilePath).AreAccessRulesProtected | Should -BeFalse
      }

      It 'knows that a local NTFS folder keeps permissions' {
        Test-BitLockerAclFileSystem -Path (Join-Path $Script:RecoveryFolder 'x.txt') | Should -BeTrue
        Test-BitLockerAclFileSystem -Path '\\servidor\recurso\x.txt' | Should -BeTrue
      }

      It 'never overwrites an existing file' {
        $saved = Save-BitLockerRecoveryProtector -MountPoint 'C:' -Folder $Script:RecoveryFolder -Display $false
        $saved.Id | Should -Be $Script:RecoveryProtectorId
        $saved.PSObject.Properties.Name | Should -Not -Contain 'RecoveryPassword'
        # A second protector with the same identifier would need the same file name
        $Script:TestVolume.KeyProtector.Clear()
        { Save-BitLockerRecoveryProtector -MountPoint 'C:' -Folder $Script:RecoveryFolder -Display $false } | Should -Throw
        @(Get-ChildItem -LiteralPath $Script:RecoveryFolder).Count | Should -Be 1
      }
    }

    Context 'Recovery folder' {
      It 'refuses folders inside the tool (<Label>)' -ForEach @(
        @{ Label = 'carpeta raíz'; Relative = $null }
        @{ Label = 'Policies'; Relative = 'Policies' }
        @{ Label = 'Logs'; Relative = 'Logs' }
        @{ Label = 'Backups'; Relative = 'Backups' }
      ) {
        $candidate = if ($Relative) { Join-Path (Get-WinEnsRoot) $Relative } else { Get-WinEnsRoot }
        Get-BitLockerRecoveryFolderProblem -Path $candidate | Should -Match 'dentro de'
      }

      It 'refuses the temporary folders' {
        Get-BitLockerRecoveryFolderProblem -Path $TestDrive | Should -Match 'dentro de'
        Get-BitLockerRecoveryFolderProblem -Path ([System.IO.Path]::GetTempPath()) | Should -Match 'dentro de'
      }

      It 'refuses relative paths, empty answers and folders that do not exist' {
        Get-BitLockerRecoveryFolderProblem -Path 'carpeta' | Should -Match 'absoluta'
        Get-BitLockerRecoveryFolderProblem -Path 'C:carpeta' | Should -Match 'absoluta'
        Get-BitLockerRecoveryFolderProblem -Path '' | Should -Not -BeNullOrEmpty
        Get-BitLockerRecoveryFolderProblem -Path 'Q:\no\existe\win-ens' | Should -Not -BeNullOrEmpty
      }

      It 'accepts an existing folder outside the tool' {
        Get-BitLockerRecoveryFolderProblem -Path ([Environment]::GetFolderPath('Windows')) | Should -BeNullOrEmpty
      }

      It 'proposes BitLockerRecoveryFolder and asks again after an invalid answer' {
        $windowsFolder = [Environment]::GetFolderPath('Windows')
        $script:Config.BitLockerRecoveryFolder = $windowsFolder
        $Script:Answers.Enqueue('relativa')
        $Script:Answers.Enqueue('')
        # Q: is not the volume being encrypted (C:), so no extra question
        Read-BitLockerRecoveryFolder -MountPoint 'Q:' | Should -Be ([System.IO.Path]::GetFullPath($windowsFolder))
        $Script:Prompts[0] | Should -Match ([regex]::Escape($windowsFolder))
      }
    }

    Context 'Restore' {
      It 'never decrypts: it reports how to decrypt when the volume was decrypted before the profile was applied' {
        $script:Info.Action = 'Restore'
        $Script:TestVolume.KeyProtector.Add([PSCustomObject]@{ KeyProtectorId = '{1}'; KeyProtectorType = 'TpmPin' })
        $Backup = @{ BitLocker_OSVolume = @{ Format = 'BitLocker'; MountPoint = 'C:'; VolumeStatus = 'FullyDecrypted'; WasDecrypted = $true } }
        Assert-Policy | Should -BeFalse
        $PolicyMeta.RestoreUnavailable | Should -BeTrue
        $PolicyMeta.RestoreUnavailableReason | Should -Match 'manage-bde -off C:'
        Restore-Policy
        Should -Invoke Add-ManualAction -Times 1 -Exactly -ParameterFilter { $Reason -match 'manage-bde -off C:' }
        Should -Invoke Remove-BitLockerProtector -Times 0 -Exactly
      }

      It 'has nothing to restore when the volume was already encrypted' {
        $script:Info.Action = 'Restore'
        $Script:TestVolume.VolumeStatus = 'FullyEncrypted'
        $Script:TestVolume.ProtectionStatus = 'On'
        $Script:TestVolume.EncryptionMethod = 'XtsAes256'
        $Backup = @{ BitLocker_OSVolume = @{ Format = 'BitLocker'; WasDecrypted = $false } }
        Assert-Policy | Should -BeTrue
      }

      It 'has nothing to restore when the volume is still decrypted' {
        $script:Info.Action = 'Restore'
        $Backup = @{ BitLocker_OSVolume = @{ Format = 'BitLocker'; WasDecrypted = $true } }
        Assert-Policy | Should -BeTrue
      }

      It 'refuses a backup without its fields' {
        $script:Info.Action = 'Restore'
        $Backup = @{ BitLocker_OSVolume = @{ Format = 'BitLocker' } }
        { Restore-Policy } | Should -Throw
      }

      It 'saves only the state of the volume in the backup' {
        $Script:TestVolume.KeyProtector.Add([PSCustomObject]@{ KeyProtectorId = '{1}'; KeyProtectorType = 'RecoveryPassword' })
        Initialize-Policy
        $Backup = @{}
        Backup-Policy
        $Backup['BitLocker_OSVolume'].WasDecrypted | Should -BeTrue
        $Backup['BitLocker_OSVolume'].ProtectorTypes | Should -Be @('RecoveryPassword')
        ($Backup | ConvertTo-Json -Depth 10) | Should -Not -Match ([regex]::Escape($Script:TestRecoveryPassword))
      }
    }
  }
}
