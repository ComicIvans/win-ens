###############################################################################
# ProfileFlow.Tests.ps1
# Pester 5+ tests for the flow of Invoke-Profile: planning, simulation,
# restart notice, validation and restore of a pre-restore copy. Invoke-Group
# is mocked: no policy is read from or applied to the computer.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeAll {
  . (Join-Path $PSScriptRoot '..\Modules\Utils.ps1')
  . (Join-Path $PSScriptRoot '..\Modules\ProfileExecutor.ps1')

  function Save-GlobalInfo { }
  function Show-Info { param($Message, [switch]$NoConsole) }
  function Show-Success { param($Message, [switch]$NoConsole) }
  function Show-Warning { param($Message, [switch]$NoConsole) }
  function Show-Header1Line { param($Text) }
  function Show-Header3Lines { param($Text) }
  # Same behaviour as Main.ps1 with StopOnProfileError disabled: errors are recorded, -2 is fatal
  function Exit-WithError {
    param($Message, [int]$Code = 1)
    if ($Code -eq -2) { throw "FATAL: $Message" }
    $Global:Info.Error = @($Global:Info.Error | Where-Object { $_ }) + @($Message)
  }

  $Script:ProfileName = 'Media_Estandar'

  function Reset-Flow {
    param([string]$Action = 'Set', [switch]$Simulate, [object]$System = $null)
    $Global:Info = [PSCustomObject]@{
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
    $Global:Config = [PSCustomObject]@{
      ScriptsEnabled          = @{ $Script:ProfileName = $true }
      CreateRestorePoint      = $false
      MaxValidationIterations = 2
    }
    $Global:BackupFolderPath = Join-Path $TestDrive "set_$([guid]::NewGuid().ToString('N'))"
    $Global:PreRestoreFolderPath = Join-Path $TestDrive "pre_$([guid]::NewGuid().ToString('N'))"
    $Global:PendingRestartPath = Join-Path $TestDrive 'pending-restart.json'
    Remove-Item -LiteralPath $Global:PendingRestartPath -ErrorAction SilentlyContinue
    $Script:Calls = New-Object System.Collections.Generic.List[string]
    $Script:NeverValid = $false
  }
}

AfterAll {
  Remove-Variable -Name Info, Config, BackupFolderPath, PreRestoreFolderPath, PendingRestartPath, GroupMetaStore, PolicyMetaStore -Scope Global -ErrorAction SilentlyContinue
}

Describe 'Invoke-Profile' {
  BeforeEach {
    Mock Clear-StaleUserHiveMount { }
    Mock Get-ProfileManifest { [PSCustomObject]@{ Groups = @([PSCustomObject]@{ Name = 'G'; Policies = @('A', 'B', 'C') }) } }
    Mock Set-PendingRestartMarker { $Script:Calls.Add('Marker'); [IO.File]::WriteAllText($Path, 'new') }
    Mock Resolve-AccessRiskPolicies { 'Continue' }
    Mock Invoke-Group {
      $Script:Calls.Add("$Action")
      switch ($Action) {
        'Initialize' {
          $Global:PolicyMetaStore[$GroupName] = [ordered]@{
            A = [PSCustomObject]@{ Initialized = $true; IsValid = $false; Description = 'A' }
            B = [PSCustomObject]@{ Initialized = $true; IsValid = $false; Description = 'B'; ManualActionOnly = $true; ManualActionReason = 'Hazlo a mano.' }
            C = [PSCustomObject]@{ Initialized = $true; IsValid = $true; Description = 'C' }
          }
          $GroupMeta.Initialized = $true
        }
        'Assert' { if ($Script:NeverValid) { $Global:AnyPolicyNotValidated = $true } }
      }
    }
  }

  It 'reports a policy that can only be fixed by hand as a manual action, without planning it as a change' {
    Reset-Flow -Action 'Set'
    Invoke-Profile -ProfileName $Script:ProfileName
    $Global:Info.Profile.Status | Should -Be 'Completed'
    $Global:Info.PlannedChanges | Should -Be 1
    @($Global:GroupMetaStore['G'].Planned.Keys) | Should -Be @('A')
    @($Global:Info.ManualActions).Count | Should -Be 1
    $Global:Info.ManualActions[0].Policy | Should -Be 'B'
    $Global:Info.ManualActions[0].Reason | Should -Be 'Hazlo a mano.'
  }

  It 'reports a version of Windows without security updates as a manual action of a <Action>' -ForEach @(
    @{ Action = 'Set'; Status = 'Unsupported' }
    @{ Action = 'Test'; Status = 'Unsupported' }
  ) {
    Reset-Flow -Action $Action -System ([PSCustomObject]@{ Support = [PSCustomObject]@{ Status = $Status; Message = 'Sin actualizaciones.' } })
    $Global:Info.ManualActions = @([PSCustomObject]@{ Group = 'Old'; Policy = 'Old'; Reason = 'previous run' })
    Invoke-Profile -ProfileName $Script:ProfileName
    $windows = @($Global:Info.ManualActions | Where-Object { $_.Group -eq 'Sistema' -and $_.Policy -eq 'Windows_Support' })
    $windows.Count | Should -Be 1
    $windows[0].Reason | Should -Be 'Sin actualizaciones.'
    @($Global:Info.ManualActions | Where-Object { $_.Group -eq 'Old' }).Count | Should -Be 0
  }

  It 'does not report a version of Windows that is supported, ending or covered by ESU as a manual action (<Status>)' -ForEach @(
    @{ Status = 'Ending' }
    @{ Status = 'Esu' }
  ) {
    Reset-Flow -Action 'Test' -System ([PSCustomObject]@{ Support = [PSCustomObject]@{ Status = $Status; Message = 'Pronto.' } })
    Invoke-Profile -ProfileName $Script:ProfileName
    @($Global:Info.ManualActions | Where-Object { $_.Group -eq 'Sistema' }).Count | Should -Be 0
  }

  It 'stops a <Action> when the manifest lists policies that do not exist, without executing any group' -ForEach @(
    @{ Action = 'Test' }
    @{ Action = 'Set' }
  ) {
    Reset-Flow -Action $Action
    Mock Get-ProfileManifest { [PSCustomObject]@{ Groups = @([PSCustomObject]@{ Name = 'G'; Policies = @('A') }); Missing = @('G/Gone') } }
    Invoke-Profile -ProfileName $Script:ProfileName
    $Script:Calls.Count | Should -Be 0
    $Global:Info.Profile.Status | Should -Be 'Cancelled'
    @($Global:Info.Error | Where-Object { $_ -match 'G/Gone' }).Count | Should -Be 1
  }

  It 'shows the notice of a policy that is going to be applied' {
    Reset-Flow
    Mock Show-Warning { }
    Mock Invoke-Group {
      $Script:Calls.Add("$Action")
      if ($Action -eq 'Initialize') {
        $Global:PolicyMetaStore[$GroupName] = [ordered]@{ A = [PSCustomObject]@{ Initialized = $true; IsValid = $false; SetNotice = 'Personaliza el texto' } }
        $GroupMeta.Initialized = $true
      }
    }
    Invoke-Profile -ProfileName $Script:ProfileName
    Should -Invoke Show-Warning -ParameterFilter { $Message -match 'Personaliza el texto' }
  }

  It 'saves the restart notice before changing anything' {
    Reset-Flow -Action 'Set'
    Invoke-Profile -ProfileName $Script:ProfileName
    $Script:Calls.IndexOf('Marker') | Should -BeGreaterThan -1
    $Script:Calls.IndexOf('Marker') | Should -BeLessThan $Script:Calls.IndexOf('Set')
  }

  It 'does not save a restart notice when only manual actions are pending' {
    Reset-Flow -Action 'Set'
    Mock Invoke-Group {
      $Script:Calls.Add("$Action")
      if ($Action -eq 'Initialize') {
        $Global:PolicyMetaStore[$GroupName] = [ordered]@{ B = [PSCustomObject]@{ Initialized = $true; IsValid = $false; ManualActionOnly = $true; ManualActionReason = 'r' } }
        $GroupMeta.Initialized = $true
      }
    }
    Invoke-Profile -ProfileName $Script:ProfileName
    $Global:Info.PlannedChanges | Should -Be 0
    $Script:Calls | Should -Not -Contain 'Marker'
    $Script:Calls | Should -Not -Contain 'Backup'
    @($Global:Info.ManualActions).Count | Should -Be 1
  }

  It 'simulates without backing up, changing or saving a restart notice, and still lists the manual actions' {
    Reset-Flow -Action 'Set' -Simulate
    Invoke-Profile -ProfileName $Script:ProfileName
    $Global:Info.Profile.Status | Should -Be 'Completed'
    $Global:Info.PlannedChanges | Should -Be 1
    $Script:Calls | Should -Not -Contain 'Backup'
    $Script:Calls | Should -Not -Contain 'Set'
    $Script:Calls | Should -Not -Contain 'Marker'
    @($Global:Info.ManualActions).Count | Should -Be 1
  }

  It 'completes with an error when validation never succeeds (non-fatal errors)' {
    Reset-Flow -Action 'Set'
    $Script:NeverValid = $true
    Invoke-Profile -ProfileName $Script:ProfileName
    $Global:Info.Profile.Status | Should -Be 'Completed'
    @($Global:Info.Error | Where-Object { $_ }).Count | Should -Be 1
    @($Script:Calls | Where-Object { $_ -eq 'Assert' }).Count | Should -Be 2
  }

  Context 'Restore' {
    BeforeEach {
      Reset-Flow -Action 'Restore'
      New-Item -Path $Global:BackupFolderPath -ItemType Directory | Out-Null
      Set-Content -LiteralPath (Join-Path $Global:BackupFolderPath 'G.json') -Value '{ "A": 1 }' -Encoding UTF8
      Mock Invoke-Group {
        $Script:Calls.Add("$Action")
        if ($Action -eq 'Initialize') {
          $Global:PolicyMetaStore[$GroupName] = [ordered]@{ A = [PSCustomObject]@{ Initialized = $true; IsValid = $false; AccessRisk = 'RemoteDesktop' } }
          $GroupMeta.Initialized = $true
        }
      }
    }

    It 'checks the remote access risk when restoring a copy taken before a restore' {
      $metadata = New-BackupMetadata -Kind PreRestore -ProfileName $Script:ProfileName
      Save-BackupMetadata -FolderPath $Global:BackupFolderPath -Metadata $metadata
      Mock Resolve-AccessRiskPolicies { 'Cancel' }
      Invoke-Profile -ProfileName $Script:ProfileName
      Should -Invoke Resolve-AccessRiskPolicies -Times 1
      $Global:Info.Profile.Status | Should -Be 'Cancelled'
      $Script:Calls | Should -Not -Contain 'Restore'
    }

    It 'checks the remote access risk when the kind of the copy cannot be confirmed (no metadata)' {
      Invoke-Profile -ProfileName $Script:ProfileName
      Should -Invoke Resolve-AccessRiskPolicies -Times 1
    }

    It 'does not ask about the remote access risk when undoing an application of the profile' {
      $metadata = New-BackupMetadata -Kind Set -ProfileName $Script:ProfileName
      Save-BackupMetadata -FolderPath $Global:BackupFolderPath -Metadata $metadata
      Invoke-Profile -ProfileName $Script:ProfileName
      Should -Invoke Resolve-AccessRiskPolicies -Times 0
      $Global:Info.Profile.Status | Should -Be 'Completed'
      $Script:Calls | Should -Contain 'Restore'
      $Script:Calls.IndexOf('Marker') | Should -BeLessThan $Script:Calls.IndexOf('Restore')
    }

    It 'keeps the restart notice when a value was restored' {
      Mock Invoke-Group {
        $Script:Calls.Add("$Action")
        if ($Action -eq 'Initialize') {
          $Global:PolicyMetaStore[$GroupName] = [ordered]@{ A = [PSCustomObject]@{ Initialized = $true; IsValid = $false } }
          $GroupMeta.Initialized = $true
        }
        if ($Action -eq 'Restore') { Register-AppliedChange }
      }
      Invoke-Profile -ProfileName $Script:ProfileName
      $Global:Info.AppliedChanges | Should -Be 1
      [IO.File]::ReadAllText($Global:PendingRestartPath) | Should -Be 'new'
    }

    It 'removes the restart notice it saved when the restore changed nothing' {
      Invoke-Profile -ProfileName $Script:ProfileName
      $Global:Info.AppliedChanges | Should -Be 0
      Test-Path -LiteralPath $Global:PendingRestartPath | Should -BeFalse
    }

    It 'neither copies nor restores anything, nor saves a restart notice, when every policy already has the value of the backup' {
      Mock Invoke-Group {
        $Script:Calls.Add("$Action")
        if ($Action -eq 'Initialize') {
          $Global:PolicyMetaStore[$GroupName] = [ordered]@{ A = [PSCustomObject]@{ Initialized = $true; IsValid = $false } }
          $GroupMeta.Initialized = $true
        }
        if ($Action -eq 'RestorePending') {
          foreach ($p in $Global:PolicyMetaStore[$GroupName].Values) { $p | Add-Member -NotePropertyName RestorePending -NotePropertyValue $false -Force }
        }
      }
      Invoke-Profile -ProfileName $Script:ProfileName
      $Script:Calls | Should -Contain 'RestorePending'
      $Script:Calls | Should -Not -Contain 'Backup'
      $Script:Calls | Should -Not -Contain 'Restore'
      $Script:Calls | Should -Not -Contain 'Assert'
      $Global:Info.PlannedChanges | Should -Be 0
      Test-Path -LiteralPath $Global:PreRestoreFolderPath | Should -BeFalse
      Test-Path -LiteralPath $Global:PendingRestartPath | Should -BeFalse
      $Global:Info.Profile.Status | Should -Be 'Completed'
    }

    It 'only copies and restores the policies that differ from the backup' {
      Mock Invoke-Group {
        $Script:Calls.Add("$Action")
        if ($Action -eq 'Initialize') {
          $Global:PolicyMetaStore[$GroupName] = [ordered]@{
            A = [PSCustomObject]@{ Initialized = $true; IsValid = $false }
            B = [PSCustomObject]@{ Initialized = $true; IsValid = $false }
          }
          $GroupMeta.Initialized = $true
        }
        if ($Action -eq 'RestorePending') {
          $Global:PolicyMetaStore[$GroupName]['A'] | Add-Member -NotePropertyName RestorePending -NotePropertyValue $true -Force
          $Global:PolicyMetaStore[$GroupName]['B'] | Add-Member -NotePropertyName RestorePending -NotePropertyValue $false -Force
        }
      }
      Set-Content -LiteralPath (Join-Path $Global:BackupFolderPath 'G.json') -Value '{ "A": 1, "B": 2 }' -Encoding UTF8
      Invoke-Profile -ProfileName $Script:ProfileName
      @($Global:GroupMetaStore['G'].Planned.Keys) | Should -Be @('A')
      $Global:Info.PlannedChanges | Should -Be 1
      $Script:Calls | Should -Contain 'Restore'
    }

    It 'does not report the version of Windows as a manual action of a restore' {
      $Global:Info.System = [PSCustomObject]@{ Support = [PSCustomObject]@{ Status = 'Unsupported'; Message = 'x' } }
      Invoke-Profile -ProfileName $Script:ProfileName
      @($Global:Info.ManualActions | Where-Object { $_.Group -eq 'Sistema' }).Count | Should -Be 0
    }

    It 'records which policies already have the value of the backup and which cannot be restored' {
      Mock Show-Warning { }
      Mock Show-Success { }
      Mock Invoke-Group {
        $Script:Calls.Add("$Action")
        if ($Action -eq 'Initialize') {
          $Global:PolicyMetaStore[$GroupName] = [ordered]@{
            A = [PSCustomObject]@{ Initialized = $true; IsValid = $true }
            B = [PSCustomObject]@{ Initialized = $true; IsValid = $true }
          }
          $GroupMeta.GroupInfo.Policies = @([PSCustomObject]@{ Name = 'A'; Status = 'Pending' }, [PSCustomObject]@{ Name = 'B'; Status = 'Pending' })
          $GroupMeta.Initialized = $true
        }
        if ($Action -eq 'RestorePending') {
          $Global:PolicyMetaStore[$GroupName]['A'] | Add-Member -NotePropertyName RestorePending -NotePropertyValue $false -Force
          $Global:PolicyMetaStore[$GroupName]['B'] | Add-Member -NotePropertyName RestorePending -NotePropertyValue $false -Force
          $Global:PolicyMetaStore[$GroupName]['B'] | Add-Member -NotePropertyName RestoreUnavailable -NotePropertyValue $true -Force
          Add-ManualAction -GroupName $GroupName -PolicyName 'B' -Reason 'La copia no contiene un valor.'
        }
      }
      Set-Content -LiteralPath (Join-Path $Global:BackupFolderPath 'G.json') -Value '{ "A": 1, "B": null }' -Encoding UTF8
      Invoke-Profile -ProfileName $Script:ProfileName
      $group = $Global:GroupMetaStore['G'].GroupInfo
      $group.Status | Should -Be 'Completed'
      @($group.Policies | Where-Object { $_.Name -eq 'A' })[0].Status | Should -Be 'Compliant'
      @($group.Policies | Where-Object { $_.Name -eq 'B' })[0].Status | Should -Be 'Skipped'
      Should -Invoke Show-Warning -ParameterFilter { $Message -match 'No hay nada que se pueda restaurar automáticamente: 1 ' }
      Should -Invoke Show-Success -Times 0 -ParameterFilter { $Message -match 'ya tiene los valores de la copia' }
      $Script:Calls | Should -Not -Contain 'Restore'
    }

    It 'puts back the previous restart notice when the restore changed nothing' {
      [IO.File]::WriteAllText($Global:PendingRestartPath, 'old')
      Invoke-Profile -ProfileName $Script:ProfileName
      [IO.File]::ReadAllText($Global:PendingRestartPath) | Should -Be 'old'
    }
  }
}

Describe 'Custom policy state between actions' {
  BeforeAll {
    $Script:PwdPath = Join-Path $PSScriptRoot '..\Policies\OP_ACC_5\Pwd_ExpireEnabled.ps1'
    $Script:PwdInfo = [PSCustomObject]@{ Name = 'Pwd_ExpireEnabled'; Status = 'Pending' }
    # Defines the functions of the policy, so that they can be mocked
    . $Script:PwdPath
    # Same steps as Invoke-Group: the script is dot-sourced again for every action, but the stored metadata object is used
    function Invoke-PwdAction {
      param($Action, $Backup)
      . $Script:PwdPath
      if ($null -eq $Script:StoredMeta) {
        $PolicyMeta | Add-Member -NotePropertyName Initialized -NotePropertyValue $false -Force
        $Script:StoredMeta = $PolicyMeta
      }
      $PolicyMeta = $Script:StoredMeta
      Invoke-CustomPolicy -GroupName 'OP_ACC_5' -PolicyInfo $Script:PwdInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action $Action
    }
  }

  It 'remembers the accounts skipped on restore, so the validation neither retries nor fails' {
    Reset-Flow -Action 'Restore'
    $Script:StoredMeta = $null
    $sid = 'S-1-5-21-1-2-3-500'
    $Script:Flips = 0
    Mock Get-PwdExpireLocalAccount { [PSCustomObject]@{ Sid = $sid; Name = 'Administrador'; Enabled = $true; NeverExpires = $true; CannotChangePassword = $false; PasswordAgeDays = 1; MaxPasswordAgeDays = 42 } }
    Mock Set-PwdExpireNeverExpires { $Script:Flips++ }
    Mock Get-CimInstance { [PSCustomObject]@{ Name = 'AppSvc'; StartName = '.\Administrador' } } -ParameterFilter { $ClassName -eq 'Win32_Service' }
    Mock Get-ScheduledTask { @() }
    Mock Get-LocalUser { @() }
    Mock Get-PwdExpireAutoLogonUser { $null }
    $backup = @{ Pwd_ExpireEnabled = @{ Format = 2; Accounts = @(@{ Sid = $sid; Name = 'Administrador'; NeverExpires = $false }) } }

    Invoke-PwdAction -Action 'Initialize' -Backup $backup
    Invoke-PwdAction -Action 'Restore' -Backup $backup
    $Global:AnyPolicyNotValidated = $false
    Invoke-PwdAction -Action 'Assert' -Backup $backup

    $Global:AnyPolicyNotValidated | Should -BeFalse
    $Script:Flips | Should -Be 0
    @($Global:Info.ManualActions).Count | Should -Be 1
    $Global:Info.ManualActions[0].Reason | Should -Match 'AppSvc'
    # Nothing was written, so the restore does not ask for a restart
    $Global:Info.AppliedChanges | Should -Be 0
  }

  It 'only saves, in the copy taken before a restore, the accounts of the backup being restored' {
    Reset-Flow -Action 'Restore'
    $Script:StoredMeta = $null
    Mock Get-PwdExpireLocalAccount {
      [PSCustomObject]@{ Sid = 'S-1-5-21-1-2-3-500'; Name = 'Administrador'; Enabled = $true; NeverExpires = $false; CannotChangePassword = $false; PasswordAgeDays = 1; MaxPasswordAgeDays = 42 }
      [PSCustomObject]@{ Sid = 'S-1-5-21-1-2-3-1001'; Name = 'ana'; Enabled = $true; NeverExpires = $true; CannotChangePassword = $false; PasswordAgeDays = 1; MaxPasswordAgeDays = 42 }
    }
    Mock Get-CimInstance { @() } -ParameterFilter { $ClassName -eq 'Win32_Service' }
    Mock Get-ScheduledTask { @() }
    Mock Get-LocalUser { @() }
    Mock Get-PwdExpireAutoLogonUser { $null }
    function Save-Backup { }
    # Same as Invoke-Group, whose parameter $GroupMeta holds the source backup and the copy taken before restoring
    function Invoke-GroupBackup {
      param($GroupMeta)
      Invoke-PwdAction -Action 'Initialize' -Backup $GroupMeta.PreRestoreBackup
      Invoke-PwdAction -Action 'Backup' -Backup $GroupMeta.PreRestoreBackup
    }
    $groupMeta = [PSCustomObject]@{
      Backup           = [ordered]@{ Pwd_ExpireEnabled = @{ Format = 2; Accounts = @(@{ Sid = 'S-1-5-21-1-2-3-500'; Name = 'Administrador'; NeverExpires = $true }) } }
      PreRestoreBackup = [ordered]@{}
    }

    Invoke-GroupBackup -GroupMeta $groupMeta

    $Global:Info.Error | Should -BeNullOrEmpty
    $saved = @($groupMeta.PreRestoreBackup['Pwd_ExpireEnabled'].Accounts)
    $saved.Count | Should -Be 1
    $saved[0].Name | Should -Be 'Administrador'
    $saved[0].NeverExpires | Should -BeFalse
  }
}