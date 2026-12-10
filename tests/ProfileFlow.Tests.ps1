###############################################################################
# ProfileFlow.Tests.ps1
# Pester 5+ tests for the flow of Invoke-Profile: planning, simulation,
# restart notice, validation and restore of a pre-restore copy. Invoke-Group
# is mocked: no policy is read from or applied to the computer.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery { . (Join-Path $PSScriptRoot 'TestHelpers.ps1'); Import-WinEnsForTest }

InModuleScope WinEns {
  BeforeAll {
    Reset-WinEnsState

    Mock Save-GlobalInfo { }
    Mock Show-Info { }
    Mock Show-Success { }
    Mock Show-Warning { }
    Mock Show-Error { }
    Mock Show-Header1Line { }
    Mock Show-Header3Lines { }
    # Same behaviour as Main.ps1 with StopOnProfileError disabled: errors are recorded, -2 is fatal. Mock bodies do not
    # get the default values of the mocked function, so -Code is read from the bound parameters
    Mock Exit-WithError {
      if ($PesterBoundParameters.ContainsKey('Code') -and $PesterBoundParameters['Code'] -eq -2) { throw "FATAL: $Message" }
      $script:Info.Error = @($script:Info.Error | Where-Object { $_ }) + @($Message)
    }

    $script:ProfileName = 'Media_Estandar'

    function Reset-Flow {
      param([string]$Action = 'Set', [switch]$Simulate, [object]$System = $null)
      $script:Info = [PSCustomObject]@{
        Timestamp      = '2026-01-01_00-00-00'
        MachineId      = 'test-machine'
        Action         = $Action
        Error          = ''
        Profile        = $null
        WhatIf         = [bool]$Simulate
        Force          = $false
        Interactive    = $false
        ManualActions  = @()
        PlannedChanges = 0
        AppliedChanges = 0
        System         = $System
      }
      $script:Config = [PSCustomObject]@{
        ScriptsEnabled          = @{ $script:ProfileName = $true }
        CreateRestorePoint      = $false
        MaxValidationIterations = 2
      }
      $script:BackupFolderPath = Join-Path $TestDrive "set_$([guid]::NewGuid().ToString('N'))"
      $script:PreRestoreFolderPath = Join-Path $TestDrive "pre_$([guid]::NewGuid().ToString('N'))"
      $script:PendingRestartPath = Join-Path $TestDrive 'pending-restart.json'
      $script:Paths.PendingRestart = $script:PendingRestartPath
      Remove-Item -LiteralPath $script:PendingRestartPath -ErrorAction SilentlyContinue
      $script:Calls = New-Object System.Collections.Generic.List[string]
      $script:NeverValid = $false
    }
  }

  AfterAll {
    Reset-WinEnsState
  }

  Describe 'Invoke-Profile' {
    BeforeEach {
      Mock Clear-StaleUserHiveMount { }
      Mock Get-ProfileManifest { [PSCustomObject]@{ Groups = @([PSCustomObject]@{ Name = 'G'; Policies = @('A', 'B', 'C') }) } }
      Mock Set-PendingRestartMarker { $script:Calls.Add('Marker'); [IO.File]::WriteAllText($Path, 'new') }
      # The real function removes a marker it cannot read, and reads the boot time of the computer
      Mock Get-PendingRestartMarker { $null }
      # Not managed by a domain, Microsoft Entra ID or an MDM, unless a test says otherwise
      Mock Get-ComputerManagement { [PSCustomObject]@{ Domain = $null; EntraJoined = $false; Mdm = $false } }
      Mock Confirm-Execution { $script:Calls.Add("Confirm:$Message"); $true }
      Mock Resolve-AccessRiskPolicies { 'Continue' }
      Mock Invoke-Group {
        $script:Calls.Add("$Action")
        switch ($Action) {
          'Initialize' {
            $script:PolicyMetaStore[$GroupName] = [ordered]@{
              A = [PSCustomObject]@{ Initialized = $true; IsValid = $false; Description = 'A' }
              B = [PSCustomObject]@{ Initialized = $true; IsValid = $false; Description = 'B'; ManualActionOnly = $true; ManualActionReason = 'Hazlo a mano.' }
              C = [PSCustomObject]@{ Initialized = $true; IsValid = $true; Description = 'C' }
            }
            $GroupMeta.Initialized = $true
          }
          'Assert' { if ($script:NeverValid) { $script:AnyPolicyNotValidated = $true } }
        }
      }
    }

    It 'reports a policy that can only be fixed by hand as a manual action, without planning it as a change' {
      Reset-Flow -Action 'Set'
      Invoke-Profile -ProfileName $script:ProfileName
      $script:Info.Profile.Status | Should -Be 'Completed'
      $script:Info.PlannedChanges | Should -Be 1
      @($script:GroupMetaStore['G'].Planned.Keys) | Should -Be @('A')
      @($script:Info.ManualActions).Count | Should -Be 1
      $script:Info.ManualActions[0].Policy | Should -Be 'B'
      $script:Info.ManualActions[0].Reason | Should -Be 'Hazlo a mano.'
    }

    It 'reports a version of Windows without security updates as a manual action of a <Action>' -ForEach @(
      @{ Action = 'Set'; Status = 'Unsupported' }
      @{ Action = 'Test'; Status = 'Unsupported' }
    ) {
      Reset-Flow -Action $Action -System ([PSCustomObject]@{ Support = [PSCustomObject]@{ Status = $Status; Message = 'Sin actualizaciones.' } })
      $script:Info.ManualActions = @([PSCustomObject]@{ Group = 'Old'; Policy = 'Old'; Reason = 'previous run' })
      Invoke-Profile -ProfileName $script:ProfileName
      $windows = @($script:Info.ManualActions | Where-Object { $_.Group -eq 'Sistema' -and $_.Policy -eq 'Windows_Support' })
      $windows.Count | Should -Be 1
      $windows[0].Reason | Should -Be 'Sin actualizaciones.'
      @($script:Info.ManualActions | Where-Object { $_.Group -eq 'Old' }).Count | Should -Be 0
    }

    It 'does not report a version of Windows that is supported, ending or covered by ESU as a manual action (<Status>)' -ForEach @(
      @{ Status = 'Ending' }
      @{ Status = 'Esu' }
    ) {
      Reset-Flow -Action 'Test' -System ([PSCustomObject]@{ Support = [PSCustomObject]@{ Status = $Status; Message = 'Pronto.' } })
      Invoke-Profile -ProfileName $script:ProfileName
      @($script:Info.ManualActions | Where-Object { $_.Group -eq 'Sistema' }).Count | Should -Be 0
    }

    It 'stops a <Action> when the manifest lists policies that do not exist, without executing any group' -ForEach @(
      @{ Action = 'Test' }
      @{ Action = 'Set' }
    ) {
      Reset-Flow -Action $Action
      Mock Get-ProfileManifest { [PSCustomObject]@{ Groups = @([PSCustomObject]@{ Name = 'G'; Policies = @('A') }); Missing = @('G/Gone') } }
      Invoke-Profile -ProfileName $script:ProfileName
      $script:Calls.Count | Should -Be 0
      $script:Info.Profile.Status | Should -Be 'Cancelled'
      @($script:Info.Error | Where-Object { $_ -match 'G/Gone' }).Count | Should -Be 1
    }

    It 'shows the notice of a policy that is going to be applied' {
      Reset-Flow
      Mock Show-Warning { }
      Mock Invoke-Group {
        $script:Calls.Add("$Action")
        if ($Action -eq 'Initialize') {
          $script:PolicyMetaStore[$GroupName] = [ordered]@{ A = [PSCustomObject]@{ Initialized = $true; IsValid = $false; SetNotice = 'Personaliza el texto' } }
          $GroupMeta.Initialized = $true
        }
      }
      Invoke-Profile -ProfileName $script:ProfileName
      Should -Invoke Show-Warning -ParameterFilter { $Message -match 'Personaliza el texto' }
    }

    It 'saves the restart notice before changing anything' {
      Reset-Flow -Action 'Set'
      Invoke-Profile -ProfileName $script:ProfileName
      $script:Calls.IndexOf('Marker') | Should -BeGreaterThan -1
      $script:Calls.IndexOf('Marker') | Should -BeLessThan $script:Calls.IndexOf('Set')
    }

    It 'does not save a restart notice when only manual actions are pending' {
      Reset-Flow -Action 'Set'
      Mock Invoke-Group {
        $script:Calls.Add("$Action")
        if ($Action -eq 'Initialize') {
          $script:PolicyMetaStore[$GroupName] = [ordered]@{ B = [PSCustomObject]@{ Initialized = $true; IsValid = $false; ManualActionOnly = $true; ManualActionReason = 'r' } }
          $GroupMeta.Initialized = $true
        }
      }
      Invoke-Profile -ProfileName $script:ProfileName
      $script:Info.PlannedChanges | Should -Be 0
      $script:Calls | Should -Not -Contain 'Marker'
      $script:Calls | Should -Not -Contain 'Backup'
      @($script:Info.ManualActions).Count | Should -Be 1
    }

    It 'simulates without backing up, changing or saving a restart notice, and still lists the manual actions' {
      Reset-Flow -Action 'Set' -Simulate
      Invoke-Profile -ProfileName $script:ProfileName
      $script:Info.Profile.Status | Should -Be 'Completed'
      $script:Info.PlannedChanges | Should -Be 1
      $script:Calls | Should -Not -Contain 'Backup'
      $script:Calls | Should -Not -Contain 'Set'
      $script:Calls | Should -Not -Contain 'Marker'
      @($script:Info.ManualActions).Count | Should -Be 1
    }

    It 'completes with an error when validation never succeeds (non-fatal errors)' {
      Reset-Flow -Action 'Set'
      $script:NeverValid = $true
      Invoke-Profile -ProfileName $script:ProfileName
      # Phase B (finding 49): a profile completed with non-fatal errors is recorded as such
      $script:Info.Profile.Status | Should -Be 'CompletedWithErrors'
      @($script:Info.Error | Where-Object { $_ }).Count | Should -Be 1
      @($script:Calls | Where-Object { $_ -eq 'Assert' }).Count | Should -Be 2
    }

    Context 'Final verification of the validation' {
      It 'verifies once, without retrying, when the last validation pass retried a policy, and ends without error if the retry worked' {
        Reset-Flow -Action 'Set'
        $script:NeverValid = $true
        Mock Invoke-Group {
          $script:Calls.Add("$Action")
          switch ($Action) {
            'Initialize' {
              $script:PolicyMetaStore[$GroupName] = [ordered]@{ A = [PSCustomObject]@{ Initialized = $true; IsValid = $false } }
              $GroupMeta.Initialized = $true
            }
            'Assert' { $script:AnyPolicyNotValidated = $true }
            # The last retry worked: reading the value again finds it right
            'Verify' { $script:PolicyMetaStore[$GroupName]['A'].IsValid = $true }
          }
        }
        Invoke-Profile -ProfileName $script:ProfileName
        @($script:Calls | Where-Object { $_ -eq 'Assert' }).Count | Should -Be 2
        @($script:Calls | Where-Object { $_ -eq 'Verify' }).Count | Should -Be 1
        $script:Info.Error | Should -BeNullOrEmpty
        $script:Info.Profile.Status | Should -Be 'Completed'
        @($script:Info.ManualActions | Where-Object { $_ }).Count | Should -Be 0
      }

      It 'names the policies that the final verification still finds wrong, and reports them as manual actions' {
        Reset-Flow -Action 'Set'
        $script:NeverValid = $true
        Invoke-Profile -ProfileName $script:ProfileName
        @($script:Calls | Where-Object { $_ -eq 'Verify' }).Count | Should -Be 1
        $errors = @($script:Info.Error | Where-Object { $_ })
        $errors.Count | Should -Be 1
        $errors[0] | Should -Match 'no se han ajustado: G/A\.'
        @($script:Info.ManualActions | Where-Object { $_.Policy -eq 'A' }).Count | Should -Be 1
      }

      It 'does not verify again when the validation succeeds' {
        Reset-Flow -Action 'Set'
        Invoke-Profile -ProfileName $script:ProfileName
        $script:Calls | Should -Not -Contain 'Verify'
        $script:Info.Profile.Status | Should -Be 'Completed'
      }
    }

    Context 'Run information' {
      It 'starts every execution with an empty list of errors and of policies missing from the configuration' {
        Reset-Flow -Action 'Test'
        $script:Info.Error = 'previous'
        $script:Info | Add-Member -NotePropertyName NotConfigured -NotePropertyValue @('Old/Old') -Force
        Invoke-Profile -ProfileName $script:ProfileName
        ($script:Info.Error -is [System.Array]) | Should -BeTrue
        @($script:Info.Error).Count | Should -Be 0
        @($script:Info.NotConfigured).Count | Should -Be 0
      }

      It 'records a profile that is skipped because it is not in the configuration' {
        Reset-Flow -Action 'Test'
        $script:Config.ScriptsEnabled = @{ Other = $true }
        Invoke-Profile -ProfileName $script:ProfileName
        $script:Info.Profile.Name | Should -Be $script:ProfileName
        $script:Info.Profile.Status | Should -Be 'Skipped'
        $script:Calls.Count | Should -Be 0
      }

      It 'records the pending restart marker of the execution' {
        Reset-Flow -Action 'Test'
        Mock Get-PendingRestartMarker { [PSCustomObject]@{ TimeUtc = [datetime]::UtcNow; ProfileName = 'Media_Estandar'; Action = 'Set' } }
        Invoke-Profile -ProfileName $script:ProfileName
        $script:Info.PendingRestart.Action | Should -Be 'Set'
      }

      It 'counts the result of the policies in Info.Summary' {
        Reset-Flow -Action 'Test'
        Mock Invoke-Group {
          if ($Action -eq 'Initialize') {
            $script:PolicyMetaStore[$GroupName] = [ordered]@{
              Ok        = [PSCustomObject]@{ Initialized = $true; IsValid = $true; Exception = $null; NotApplicable = $null }
              Bad       = [PSCustomObject]@{ Initialized = $true; IsValid = $false }
              Alt       = [PSCustomObject]@{ Initialized = $true; IsValid = $false; Exception = [PSCustomObject]@{ Justification = 'j'; HasValue = $true; Value = 1 } }
              Justified = [PSCustomObject]@{ Initialized = $true; IsValid = $false; Exception = [PSCustomObject]@{ Justification = 'j'; HasValue = $false; Value = $null } }
              Na        = [PSCustomObject]@{ Initialized = $true; IsValid = $false; NotApplicable = 'Sin efecto en equipo independiente' }
            }
            $GroupMeta.GroupInfo.Policies = @(foreach ($name in @('Ok', 'Bad', 'Alt', 'Justified', 'Na', 'Off')) { [PSCustomObject]@{ Name = $name; Status = 'Loaded' } })
            $GroupMeta.Initialized = $true
            Add-NotConfiguredPolicy -GroupName $GroupName -PolicyName 'Off'
          }
        }
        Invoke-Profile -ProfileName $script:ProfileName
        $summary = $script:Info.Summary
        $summary.Compliant | Should -Be 1
        $summary.NonCompliant | Should -Be 2
        $summary.Exceptions | Should -Be 1
        $summary.NotApplicable | Should -Be 1
        $summary.NotChecked | Should -Be 1
        $summary.NotConfigured | Should -Be 1
        $summary.ManualActions | Should -Be 0
      }

      It 'counts the policies of a group that was not executed as not checked' {
        Reset-Flow -Action 'Test'
        Mock Invoke-Group {
          if ($Action -eq 'Initialize') {
            $GroupMeta.GroupInfo.Status = 'Skipped'
            $GroupMeta.SkippedPolicies = [ordered]@{ A = [PSCustomObject]@{ Name = 'A' }; B = [PSCustomObject]@{ Name = 'B' } }
          }
        }
        Invoke-Profile -ProfileName $script:ProfileName
        $script:Info.Summary.NotChecked | Should -Be 2
      }
    }

    Context 'Exceptions and policies without effect' {
      It 'neither plans nor applies a justified exception nor a policy without effect on this computer' {
        Reset-Flow -Action 'Set'
        Mock Invoke-Group {
          $script:Calls.Add("$Action")
          if ($Action -eq 'Initialize') {
            $script:PolicyMetaStore[$GroupName] = [ordered]@{
              A = [PSCustomObject]@{ Initialized = $true; IsValid = $false; Exception = [PSCustomObject]@{ Justification = 'Aprobada por el comité'; HasValue = $false; Value = $null } }
              B = [PSCustomObject]@{ Initialized = $true; IsValid = $false; NotApplicable = 'Sin efecto en equipo independiente' }
              C = [PSCustomObject]@{ Initialized = $true; IsValid = $false; Exception = [PSCustomObject]@{ Justification = 'Valor propio'; HasValue = $true; Value = 3 } }
            }
            $GroupMeta.GroupInfo.Policies = @(foreach ($name in @('A', 'B', 'C')) { [PSCustomObject]@{ Name = $name; Status = 'Loaded' } })
            $GroupMeta.Initialized = $true
          }
        }
        Invoke-Profile -ProfileName $script:ProfileName
        # An exception with an alternative value is applied with that value
        @($script:GroupMetaStore['G'].Planned.Keys) | Should -Be @('C')
        $script:Info.PlannedChanges | Should -Be 1
        $policies = $script:GroupMetaStore['G'].GroupInfo.Policies
        @($policies | Where-Object { $_.Name -eq 'A' })[0].SkipReason | Should -Be 'Exception'
        @($policies | Where-Object { $_.Name -eq 'B' })[0].SkipReason | Should -Be 'NotApplicable'
        Should -Invoke Show-Info -ParameterFilter { $Message -match 'Excepción justificada \(Aprobada por el comité\)' }
        @($script:Info.ManualActions | Where-Object { $_ }).Count | Should -Be 0
      }

      It 'warns about the passwords that a maximum password age would make expire' {
        if (-not (Get-Command -Name Get-PasswordAgeExpiryWarning -ErrorAction SilentlyContinue)) {
          Set-ItResult -Skipped -Because 'Get-PasswordAgeExpiryWarning (LocalAccounts.ps1) no está disponible'
          return
        }
        Reset-Flow -Action 'Set' -Simulate
        Mock Get-PasswordAgeExpiryWarning { @([PSCustomObject]@{ Name = 'ana' }, [PSCustomObject]@{ Name = 'luis' }) }
        Mock Invoke-Group {
          if ($Action -eq 'Initialize') {
            $script:PolicyMetaStore[$GroupName] = [ordered]@{
              Pwd_MaximumPasswordAge = [PSCustomObject]@{ Initialized = $true; IsValid = $false; Type = 'Security'; Property = 'MaximumPasswordAge'; ExpectedValue = 60 }
            }
            $GroupMeta.Initialized = $true
          }
        }
        Invoke-Profile -ProfileName $script:ProfileName
        Should -Invoke Get-PasswordAgeExpiryWarning -Times 1 -ParameterFilter { $MaximumAgeDays -eq 60 }
        Should -Invoke Show-Warning -ParameterFilter { $Message -match 'Pwd_MaximumPasswordAge' -and $Message -match 'ana, luis' }
      }
    }

    Context 'Managed computer' {
      BeforeEach {
        Mock Get-ComputerManagement { [PSCustomObject]@{ Domain = 'CONTOSO'; EntraJoined = $false; Mdm = $true } }
      }

      It 'does not apply a profile to a managed computer in a non-interactive execution without -Force' {
        Reset-Flow -Action 'Set'
        Invoke-Profile -ProfileName $script:ProfileName
        $script:Info.Profile.Status | Should -Be 'Cancelled'
        $script:Calls | Should -Not -Contain 'Backup'
        $script:Calls | Should -Not -Contain 'Set'
        Should -Invoke Show-Error -ParameterFilter { $Message -match '-Force' }
      }

      It 'applies it with -Force, after warning' {
        Reset-Flow -Action 'Set'
        $script:Info.Force = $true
        Invoke-Profile -ProfileName $script:ProfileName
        $script:Info.Profile.Status | Should -Be 'Completed'
        $script:Calls | Should -Contain 'Set'
        Should -Invoke Show-Warning -ParameterFilter { $Message -match "dominio 'CONTOSO'" -and $Message -match 'MDM' }
      }

      It 'asks for confirmation in an interactive execution, naming who manages the computer' {
        Reset-Flow -Action 'Set'
        $script:Info.Interactive = $true
        Invoke-Profile -ProfileName $script:ProfileName
        @($script:Calls | Where-Object { $_ -like 'Confirm:*gestionado*' }).Count | Should -Be 1
        $script:Calls | Should -Contain 'Set'
      }

      It 'uses the management found by the system checks of the execution' {
        Reset-Flow -Action 'Set' -System ([PSCustomObject]@{ Management = [PSCustomObject]@{ Domain = $null; EntraJoined = $false; Mdm = $false } })
        Invoke-Profile -ProfileName $script:ProfileName
        Should -Invoke Get-ComputerManagement -Times 0
        $script:Calls | Should -Contain 'Set'
      }

      It 'does not ask anything in a simulation' {
        Reset-Flow -Action 'Set' -Simulate
        Invoke-Profile -ProfileName $script:ProfileName
        $script:Info.Profile.Status | Should -Be 'Completed'
        Should -Invoke Show-Error -Times 0
      }
    }

    Context 'Restore' {
      BeforeEach {
        Reset-Flow -Action 'Restore'
        New-Item -Path $script:BackupFolderPath -ItemType Directory | Out-Null
        Set-Content -LiteralPath (Join-Path $script:BackupFolderPath 'G.json') -Value '{ "A": 1 }' -Encoding UTF8
        Mock Invoke-Group {
          $script:Calls.Add("$Action")
          if ($Action -eq 'Initialize') {
            $script:PolicyMetaStore[$GroupName] = [ordered]@{ A = [PSCustomObject]@{ Initialized = $true; IsValid = $false; AccessRisk = 'RemoteDesktop' } }
            $GroupMeta.Initialized = $true
          }
        }
      }

      It 'checks the remote access risk when restoring a copy taken before a restore' {
        $metadata = New-BackupMetadata -Kind PreRestore -ProfileName $script:ProfileName
        Save-BackupMetadata -FolderPath $script:BackupFolderPath -Metadata $metadata
        Mock Resolve-AccessRiskPolicies { 'Cancel' }
        Invoke-Profile -ProfileName $script:ProfileName
        Should -Invoke Resolve-AccessRiskPolicies -Times 1
        $script:Info.Profile.Status | Should -Be 'Cancelled'
        $script:Calls | Should -Not -Contain 'Restore'
      }

      It 'lists the changes and asks before restoring in an interactive execution, and cancels when the answer is no' {
        Mock Show-RestoreChanges { $script:Calls.Add('ShowChanges'); 1 }
        Mock Confirm-Execution { $script:Calls.Add("Confirm:$Message"); $false }
        $script:Info.Interactive = $true
        Invoke-Profile -ProfileName $script:ProfileName
        $script:Info.Profile.Status | Should -Be 'Cancelled'
        $script:Calls | Should -Contain 'ShowChanges'
        @($script:Calls | Where-Object { $_ -like 'Confirm:*Se van a restaurar*' }).Count | Should -Be 1
        $script:Calls.IndexOf('ShowChanges') | Should -BeLessThan $script:Calls.IndexOf(@($script:Calls | Where-Object { $_ -like 'Confirm:*' })[0])
        $script:Calls | Should -Not -Contain 'Restore'
        Test-Path -LiteralPath $script:PreRestoreFolderPath | Should -BeFalse
      }

      It 'lists the changes without asking in a non-interactive execution' {
        Mock Show-RestoreChanges { $script:Calls.Add('ShowChanges'); 1 }
        Invoke-Profile -ProfileName $script:ProfileName
        Should -Invoke Show-RestoreChanges -Times 1 -Exactly -ParameterFilter { $ProfileName -eq $script:ProfileName -and @($Groups).Count -eq 1 }
        @($script:Calls | Where-Object { $_ -like 'Confirm:*' }).Count | Should -Be 0
        $script:Calls | Should -Contain 'Restore'
      }

      It 'checks the remote access risk when the kind of the copy cannot be confirmed (no metadata)' {
        Invoke-Profile -ProfileName $script:ProfileName
        Should -Invoke Resolve-AccessRiskPolicies -Times 1
      }

      It 'does not ask about the remote access risk when undoing an application of the profile' {
        $metadata = New-BackupMetadata -Kind Set -ProfileName $script:ProfileName
        Save-BackupMetadata -FolderPath $script:BackupFolderPath -Metadata $metadata
        Invoke-Profile -ProfileName $script:ProfileName
        Should -Invoke Resolve-AccessRiskPolicies -Times 0
        $script:Info.Profile.Status | Should -Be 'Completed'
        $script:Calls | Should -Contain 'Restore'
        $script:Calls.IndexOf('Marker') | Should -BeLessThan $script:Calls.IndexOf('Restore')
      }

      It 'keeps the restart notice when a value was restored' {
        Mock Invoke-Group {
          $script:Calls.Add("$Action")
          if ($Action -eq 'Initialize') {
            $script:PolicyMetaStore[$GroupName] = [ordered]@{ A = [PSCustomObject]@{ Initialized = $true; IsValid = $false } }
            $GroupMeta.Initialized = $true
          }
          if ($Action -eq 'Restore') { Register-AppliedChange }
        }
        Invoke-Profile -ProfileName $script:ProfileName
        $script:Info.AppliedChanges | Should -Be 1
        [IO.File]::ReadAllText($script:PendingRestartPath) | Should -Be 'new'
      }

      It 'removes the restart notice it saved when the restore changed nothing' {
        Invoke-Profile -ProfileName $script:ProfileName
        $script:Info.AppliedChanges | Should -Be 0
        Test-Path -LiteralPath $script:PendingRestartPath | Should -BeFalse
      }

      It 'neither copies nor restores anything, nor saves a restart notice, when every policy already has the value of the backup' {
        Mock Invoke-Group {
          $script:Calls.Add("$Action")
          if ($Action -eq 'Initialize') {
            $script:PolicyMetaStore[$GroupName] = [ordered]@{ A = [PSCustomObject]@{ Initialized = $true; IsValid = $false } }
            $GroupMeta.Initialized = $true
          }
          if ($Action -eq 'RestorePending') {
            foreach ($p in $script:PolicyMetaStore[$GroupName].Values) { $p | Add-Member -NotePropertyName RestorePending -NotePropertyValue $false -Force }
          }
        }
        Invoke-Profile -ProfileName $script:ProfileName
        $script:Calls | Should -Contain 'RestorePending'
        $script:Calls | Should -Not -Contain 'Backup'
        $script:Calls | Should -Not -Contain 'Restore'
        $script:Calls | Should -Not -Contain 'Assert'
        $script:Info.PlannedChanges | Should -Be 0
        Test-Path -LiteralPath $script:PreRestoreFolderPath | Should -BeFalse
        Test-Path -LiteralPath $script:PendingRestartPath | Should -BeFalse
        $script:Info.Profile.Status | Should -Be 'Completed'
      }

      It 'only copies and restores the policies that differ from the backup' {
        Mock Invoke-Group {
          $script:Calls.Add("$Action")
          if ($Action -eq 'Initialize') {
            $script:PolicyMetaStore[$GroupName] = [ordered]@{
              A = [PSCustomObject]@{ Initialized = $true; IsValid = $false }
              B = [PSCustomObject]@{ Initialized = $true; IsValid = $false }
            }
            $GroupMeta.Initialized = $true
          }
          if ($Action -eq 'RestorePending') {
            $script:PolicyMetaStore[$GroupName]['A'] | Add-Member -NotePropertyName RestorePending -NotePropertyValue $true -Force
            $script:PolicyMetaStore[$GroupName]['B'] | Add-Member -NotePropertyName RestorePending -NotePropertyValue $false -Force
          }
        }
        Set-Content -LiteralPath (Join-Path $script:BackupFolderPath 'G.json') -Value '{ "A": 1, "B": 2 }' -Encoding UTF8
        Invoke-Profile -ProfileName $script:ProfileName
        @($script:GroupMetaStore['G'].Planned.Keys) | Should -Be @('A')
        $script:Info.PlannedChanges | Should -Be 1
        $script:Calls | Should -Contain 'Restore'
      }

      It 'does not report the version of Windows as a manual action of a restore' {
        $script:Info.System = [PSCustomObject]@{ Support = [PSCustomObject]@{ Status = 'Unsupported'; Message = 'x' } }
        Invoke-Profile -ProfileName $script:ProfileName
        @($script:Info.ManualActions | Where-Object { $_.Group -eq 'Sistema' }).Count | Should -Be 0
      }

      It 'records which policies already have the value of the backup and which cannot be restored' {
        Mock Show-Warning { }
        Mock Show-Success { }
        Mock Invoke-Group {
          $script:Calls.Add("$Action")
          if ($Action -eq 'Initialize') {
            $script:PolicyMetaStore[$GroupName] = [ordered]@{
              A = [PSCustomObject]@{ Initialized = $true; IsValid = $true }
              B = [PSCustomObject]@{ Initialized = $true; IsValid = $true }
            }
            $GroupMeta.GroupInfo.Policies = @([PSCustomObject]@{ Name = 'A'; Status = 'Pending' }, [PSCustomObject]@{ Name = 'B'; Status = 'Pending' })
            $GroupMeta.Initialized = $true
          }
          if ($Action -eq 'RestorePending') {
            $script:PolicyMetaStore[$GroupName]['A'] | Add-Member -NotePropertyName RestorePending -NotePropertyValue $false -Force
            $script:PolicyMetaStore[$GroupName]['B'] | Add-Member -NotePropertyName RestorePending -NotePropertyValue $false -Force
            $script:PolicyMetaStore[$GroupName]['B'] | Add-Member -NotePropertyName RestoreUnavailable -NotePropertyValue $true -Force
            Add-ManualAction -GroupName $GroupName -PolicyName 'B' -Reason 'La copia no contiene un valor.'
          }
        }
        Set-Content -LiteralPath (Join-Path $script:BackupFolderPath 'G.json') -Value '{ "A": 1, "B": null }' -Encoding UTF8
        Invoke-Profile -ProfileName $script:ProfileName
        $group = $script:GroupMetaStore['G'].GroupInfo
        $group.Status | Should -Be 'Completed'
        @($group.Policies | Where-Object { $_.Name -eq 'A' })[0].Status | Should -Be 'Compliant'
        @($group.Policies | Where-Object { $_.Name -eq 'B' })[0].Status | Should -Be 'Skipped'
        Should -Invoke Show-Warning -ParameterFilter { $Message -match 'No hay nada que se pueda restaurar automáticamente: 1 ' }
        Should -Invoke Show-Success -Times 0 -ParameterFilter { $Message -match 'ya tiene los valores de la copia' }
        $script:Calls | Should -Not -Contain 'Restore'
      }

      It 'puts back the previous restart notice when the restore changed nothing' {
        [IO.File]::WriteAllText($script:PendingRestartPath, 'old')
        Invoke-Profile -ProfileName $script:ProfileName
        [IO.File]::ReadAllText($script:PendingRestartPath) | Should -Be 'old'
      }

      It 'completes with an error, naming the policies, when a restore never validates (non-fatal errors)' {
        $metadata = New-BackupMetadata -Kind Set -ProfileName $script:ProfileName
        Save-BackupMetadata -FolderPath $script:BackupFolderPath -Metadata $metadata
        Mock Invoke-Group {
          $script:Calls.Add("$Action")
          switch ($Action) {
            'Initialize' {
              $script:PolicyMetaStore[$GroupName] = [ordered]@{ A = [PSCustomObject]@{ Initialized = $true; IsValid = $false } }
              $GroupMeta.Initialized = $true
            }
            'Assert' { $script:AnyPolicyNotValidated = $true }
            # The value still differs from the backup when it is read again
            'Verify' { $script:PolicyMetaStore[$GroupName]['A'] | Add-Member -NotePropertyName RestorePending -NotePropertyValue $true -Force }
          }
        }
        Invoke-Profile -ProfileName $script:ProfileName
        $script:Info.Profile.Status | Should -Be 'CompletedWithErrors'
        $errors = @($script:Info.Error | Where-Object { $_ })
        $errors.Count | Should -Be 1
        $errors[0] | Should -Match 'no se han restaurado: G/A\.'
        @($script:Calls | Where-Object { $_ -eq 'Assert' }).Count | Should -Be $script:Config.MaxValidationIterations
        @($script:Calls | Where-Object { $_ -eq 'Verify' }).Count | Should -Be 1
      }

      It 'ends a restore without error when the final verification finds the values of the backup' {
        $metadata = New-BackupMetadata -Kind Set -ProfileName $script:ProfileName
        Save-BackupMetadata -FolderPath $script:BackupFolderPath -Metadata $metadata
        Mock Invoke-Group {
          $script:Calls.Add("$Action")
          switch ($Action) {
            'Initialize' {
              $script:PolicyMetaStore[$GroupName] = [ordered]@{ A = [PSCustomObject]@{ Initialized = $true; IsValid = $false } }
              $GroupMeta.Initialized = $true
            }
            'Assert' { $script:AnyPolicyNotValidated = $true }
            'Verify' { $script:PolicyMetaStore[$GroupName]['A'] | Add-Member -NotePropertyName RestorePending -NotePropertyValue $false -Force }
          }
        }
        Invoke-Profile -ProfileName $script:ProfileName
        $script:Info.Error | Should -BeNullOrEmpty
        $script:Info.Profile.Status | Should -Be 'Completed'
      }

      It 'does not restore a justified exception' {
        Mock Invoke-Group {
          $script:Calls.Add("$Action")
          if ($Action -eq 'Initialize') {
            $script:PolicyMetaStore[$GroupName] = [ordered]@{
              A = [PSCustomObject]@{ Initialized = $true; IsValid = $false; Exception = [PSCustomObject]@{ Justification = 'Aprobada'; HasValue = $false; Value = $null } }
            }
            $GroupMeta.GroupInfo.Policies = @([PSCustomObject]@{ Name = 'A'; Status = 'Loaded' })
            $GroupMeta.Initialized = $true
          }
        }
        Invoke-Profile -ProfileName $script:ProfileName
        $script:Info.PlannedChanges | Should -Be 0
        $script:Calls | Should -Not -Contain 'Restore'
        $script:GroupMetaStore['G'].GroupInfo.Policies[0].SkipReason | Should -Be 'Exception'
      }

      It 'does not restore a copy on a managed computer in a non-interactive execution without -Force' {
        $metadata = New-BackupMetadata -Kind Set -ProfileName $script:ProfileName
        Save-BackupMetadata -FolderPath $script:BackupFolderPath -Metadata $metadata
        Mock Get-ComputerManagement { [PSCustomObject]@{ Domain = $null; EntraJoined = $true; Mdm = $false } }
        Invoke-Profile -ProfileName $script:ProfileName
        $script:Info.Profile.Status | Should -Be 'Cancelled'
        $script:Calls | Should -Not -Contain 'Restore'
        Test-Path -LiteralPath $script:PreRestoreFolderPath | Should -BeFalse
      }
    }
  }

  Describe 'Custom policy state between actions' {
    BeforeAll {
      $script:PwdPath = Join-Path (Get-WinEnsRoot) 'Policies\OP_ACC_5\Pwd_ExpireEnabled.ps1'
      $script:PwdInfo = [PSCustomObject]@{ Name = 'Pwd_ExpireEnabled'; Status = 'Pending' }
      $script:StoredMeta = $null
      # Defines the functions of the policy, so that they can be mocked
      . $script:PwdPath
      # Same steps as Invoke-Group: the script is dot-sourced again for every action, but the stored metadata object is used
      function Invoke-PwdAction {
        param($Action, $Backup, $SourceBackup)
        . $script:PwdPath
        if ($null -eq $script:StoredMeta) {
          $PolicyMeta | Add-Member -NotePropertyName Initialized -NotePropertyValue $false -Force
          $script:StoredMeta = $PolicyMeta
        }
        $PolicyMeta = $script:StoredMeta
        $sourceArgument = @{}
        if ($null -ne $SourceBackup) { $sourceArgument['SourceBackup'] = $SourceBackup }
        Invoke-CustomPolicy -GroupName 'OP_ACC_5' -PolicyInfo $script:PwdInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action $Action @sourceArgument
      }
    }

    It 'remembers the accounts skipped on restore, so the validation neither retries nor fails' {
      Reset-Flow -Action 'Restore'
      $script:StoredMeta = $null
      $sid = 'S-1-5-21-1-2-3-500'
      $script:Flips = 0
      Mock Get-PwdExpireLocalAccount { [PSCustomObject]@{ Sid = $sid; Name = 'Administrador'; Enabled = $true; NeverExpires = $true; CannotChangePassword = $false; PasswordAgeDays = 1; MaxPasswordAgeDays = 42 } }
      Mock Set-PwdExpireNeverExpires { $script:Flips++ }
      Mock Get-CimInstance { [PSCustomObject]@{ Name = 'AppSvc'; StartName = '.\Administrador' } } -ParameterFilter { $ClassName -eq 'Win32_Service' }
      Mock Get-ScheduledTask { @() }
      Mock Get-LocalUser { @() }
      Mock Get-PwdExpireAutoLogonUser { $null }
      $backup = @{ Pwd_ExpireEnabled = @{ Format = 2; Accounts = @(@{ Sid = $sid; Name = 'Administrador'; NeverExpires = $false }) } }

      Invoke-PwdAction -Action 'Initialize' -Backup $backup
      Invoke-PwdAction -Action 'Restore' -Backup $backup
      $script:AnyPolicyNotValidated = $false
      Invoke-PwdAction -Action 'Assert' -Backup $backup

      $script:AnyPolicyNotValidated | Should -BeFalse
      $script:Flips | Should -Be 0
      @($script:Info.ManualActions).Count | Should -Be 1
      $script:Info.ManualActions[0].Reason | Should -Match 'AppSvc'
      # Nothing was written, so the restore does not ask for a restart
      $script:Info.AppliedChanges | Should -Be 0
    }

    It 'only saves, in the copy taken before a restore, the accounts of the backup being restored' {
      Reset-Flow -Action 'Restore'
      $script:StoredMeta = $null
      Mock Get-PwdExpireLocalAccount {
        [PSCustomObject]@{ Sid = 'S-1-5-21-1-2-3-500'; Name = 'Administrador'; Enabled = $true; NeverExpires = $false; CannotChangePassword = $false; PasswordAgeDays = 1; MaxPasswordAgeDays = 42 }
        [PSCustomObject]@{ Sid = 'S-1-5-21-1-2-3-1001'; Name = 'ana'; Enabled = $true; NeverExpires = $true; CannotChangePassword = $false; PasswordAgeDays = 1; MaxPasswordAgeDays = 42 }
      }
      Mock Get-CimInstance { @() } -ParameterFilter { $ClassName -eq 'Win32_Service' }
      Mock Get-ScheduledTask { @() }
      Mock Get-LocalUser { @() }
      Mock Get-PwdExpireAutoLogonUser { $null }
      # The group has no open backup file here: the real Save-Backup would end the execution
      Mock Save-Backup { }
      # Same as Invoke-Group, whose parameter $GroupMeta holds the source backup and the copy taken before restoring
      function Invoke-GroupBackup {
        param($GroupMeta)
        Invoke-PwdAction -Action 'Initialize' -Backup $GroupMeta.PreRestoreBackup -SourceBackup $GroupMeta.Backup
        Invoke-PwdAction -Action 'Backup' -Backup $GroupMeta.PreRestoreBackup -SourceBackup $GroupMeta.Backup
      }
      $groupMeta = [PSCustomObject]@{
        Backup           = [ordered]@{ Pwd_ExpireEnabled = @{ Format = 2; Accounts = @(@{ Sid = 'S-1-5-21-1-2-3-500'; Name = 'Administrador'; NeverExpires = $true }) } }
        PreRestoreBackup = [ordered]@{}
      }

      Invoke-GroupBackup -GroupMeta $groupMeta

      $script:Info.Error | Should -BeNullOrEmpty
      $saved = @($groupMeta.PreRestoreBackup['Pwd_ExpireEnabled'].Accounts)
      $saved.Count | Should -Be 1
      $saved[0].Name | Should -Be 'Administrador'
      $saved[0].NeverExpires | Should -BeFalse
    }
  }

  Describe 'Resolve-AccessRiskPolicies with the risks added in 3.0.0' {
    BeforeAll {
      # Plan of one group with a policy of each new risk and one without risk
      function Set-RiskPlan {
        $policyNames = @('Apps', 'Acl', 'Plain')
        $planned = [ordered]@{}
        foreach ($name in $policyNames) { $planned[$name] = $true }
        $script:GroupMetaStore = @{
          G = [PSCustomObject]@{
            Planned   = $planned
            GroupInfo = [PSCustomObject]@{ Status = 'Running'; Policies = @($policyNames | ForEach-Object { [PSCustomObject]@{ Name = $_; Status = 'Planned' } }) }
          }
        }
        $script:PolicyMetaStore = @{
          G = [ordered]@{
            Apps  = [PSCustomObject]@{ Name = 'Apps'; Description = 'Aplicaciones'; AccessRisk = 'IrreversibleRemoval' }
            Acl   = [PSCustomObject]@{ Name = 'Acl'; Description = 'Permisos'; AccessRisk = 'SystemFileAcl' }
            Plain = [PSCustomObject]@{ Name = 'Plain'; Description = 'Otra' }
          }
        }
      }
    }

    BeforeEach {
      Reset-Flow
      Set-RiskPlan
      $script:RiskWarnings = New-Object System.Collections.Generic.List[string]
      Mock Show-Warning { $script:RiskWarnings.Add("$Message") }
      Mock Write-Host { }
      Mock Add-ManualAction { }
      Mock Test-RemoteDesktopSession { $false }
      Mock Get-VirtualizationPlatform { $null }
    }

    It 'always warns about them and excludes them in a non-interactive execution' {
      Resolve-AccessRiskPolicies -Groups @([PSCustomObject]@{ Name = 'G' }) | Should -Be 'Continue'
      @($script:GroupMetaStore.G.Planned.Keys) | Should -Be @('Plain')
      ($script:RiskWarnings -join "`n") | Should -Match 'No se pueden restaurar con la herramienta'
      ($script:RiskWarnings -join "`n") | Should -Match 'TrustedInstaller perderá el acceso'
      Should -Invoke Add-ManualAction -Times 1 -Exactly -ParameterFilter { $PolicyName -eq 'Apps' -and $Reason -match 'no puede reinstalar' }
      Should -Invoke Add-ManualAction -Times 1 -Exactly -ParameterFilter { $PolicyName -eq 'Acl' -and $Reason -match 'permisos de archivos del sistema' }
      $skipped = @($script:GroupMetaStore.G.GroupInfo.Policies | Where-Object { $_.Status -eq 'Skipped' } | ForEach-Object { $_.Name })
      $skipped | Should -Be @('Apps', 'Acl')
      Should -Invoke Test-RemoteDesktopSession -Times 0 -Exactly
    }

    It 'applies them with -Force' {
      $script:Info.Force = $true
      Resolve-AccessRiskPolicies -Groups @([PSCustomObject]@{ Name = 'G' }) | Should -Be 'Continue'
      @($script:GroupMetaStore.G.Planned.Keys) | Should -Be @('Apps', 'Acl', 'Plain')
      Should -Invoke Add-ManualAction -Times 0 -Exactly
    }

    It 'asks in an interactive execution and can cancel it' {
      $script:Info.Interactive = $true
      Mock Read-Host { '3' }
      Resolve-AccessRiskPolicies -Groups @([PSCustomObject]@{ Name = 'G' }) | Should -Be 'Cancel'
      Mock Read-Host { '2' }
      Resolve-AccessRiskPolicies -Groups @([PSCustomObject]@{ Name = 'G' }) | Should -Be 'Continue'
      @($script:GroupMetaStore.G.Planned.Keys) | Should -Be @('Apps', 'Acl', 'Plain')
    }

    It 'keeps them in the plan of a simulation, which changes nothing, so that it lists them' {
      Reset-Flow -Simulate
      Set-RiskPlan
      Mock Show-Info { }
      Resolve-AccessRiskPolicies -Groups @([PSCustomObject]@{ Name = 'G' }) | Should -Be 'Continue'
      @($script:GroupMetaStore.G.Planned.Keys) | Should -Be @('Apps', 'Acl', 'Plain')
      Should -Invoke Add-ManualAction -Times 0 -Exactly
      Should -Invoke Show-Info -Times 1 -Exactly -ParameterFilter { $Message -match 'Simulación' }
    }

    It 'does not ask about removals in a restore, which never removes anything' {
      Reset-Flow -Action 'Restore'
      Set-RiskPlan
      Resolve-AccessRiskPolicies -Groups @([PSCustomObject]@{ Name = 'G' }) | Should -Be 'Continue'
      @($script:GroupMetaStore.G.Planned.Keys) | Should -Be @('Apps', 'Plain')
      ($script:RiskWarnings -join "`n") | Should -Not -Match 'No se pueden restaurar con la herramienta'
      ($script:RiskWarnings -join "`n") | Should -Match 'TrustedInstaller'
    }
  }
}
