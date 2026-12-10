###############################################################################
# Cli.Tests.ps1
# Pester 5+ tests for the start and end of an execution: entry checks of
# Invoke-WinEns, mutex, interrupted executions, Windows Event Log, profile and
# backup selection in non-interactive executions, restore checks and summary,
# exit codes for policies missing from the configuration, data folders and log
# retention. Everything that touches the system is mocked or uses TestDrive.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery { . (Join-Path $PSScriptRoot 'TestHelpers.ps1'); Import-WinEnsForTest }

InModuleScope WinEns {
  BeforeAll {
    Reset-WinEnsState

    # Info object of an execution, with the members that Invoke-WinEns creates
    function New-TestInfo {
      param([string]$Action = 'Test', [switch]$Interactive)
      [PSCustomObject]@{
        Timestamp      = '2026-12-09_10-00-00'
        StartTime      = '2026-12-09T10:00:00.0000000+01:00'
        ToolVersion    = '3.0.0'
        MachineId      = '6d0f4f3e-8a0c-4d65-9b8e-2f7c1a9b4e21'
        ComputerName   = 'PC-TEST'
        Operator       = [ordered]@{ Name = 'PC-TEST\admin'; Sid = 'S-1-5-21-1-2-3-500' }
        Action         = $Action
        Error          = @()
        Profile        = $null
        WhatIf         = $false
        Force          = $false
        Interactive    = [bool]$Interactive
        ManualActions  = @()
        PlannedChanges = 0
        AppliedChanges = 0
        System         = $null
        Summary        = [ordered]@{ Compliant = 10; NonCompliant = 4; NotChecked = 1; Exceptions = 2; NotApplicable = 3; ManualActions = 0; NotConfigured = 0 }
        NotConfigured  = @()
        PendingRestart = $null
      }
    }

    # Runs Complete-Execution and returns the exit code it would use (Exit-WinEnsRun and Exit-WithError are mocked)
    function Get-TestExitCode {
      param([string]$ProfileName = 'Media_Estandar')
      try { Complete-Execution -ProfileName $ProfileName } catch { if ("$_" -match '^EXIT:(\d+)$') { return [int]$Matches[1] } throw }
      throw 'Complete-Execution did not exit'
    }
  }

  AfterAll {
    Reset-WinEnsState
    Remove-Variable -Name EventEntries, Warnings, InfoMessages, HostLines, TestBackup, TestMetadata, Probe -Scope Script -ErrorAction SilentlyContinue
  }

  Describe 'Invoke-WinEns entry checks' {
    BeforeEach {
      Mock Write-Host {}
      Mock Lock-WinEnsRun { $true }
      Mock Unlock-WinEnsRun {}
      Mock Get-WinEnsMachineId { throw 'the execution should not get this far' }
    }

    It 'rejects a -ConfigFile <Case> before doing anything' -ForEach @(
      @{ Case = 'outside the folder of the tool'; Path = '..\config.json' }
      @{ Case = 'with an absolute path'; Path = 'C:\cfg\config.json' }
    ) {
      { Invoke-WinEns -Action Test -ProfileName 'Media_Estandar' -ConfigFile $Path } | Should -Throw -ErrorId 'WinEns.Exit'
      Should -Invoke Lock-WinEnsRun -Times 0 -Exactly
      Should -Invoke Write-Host -ParameterFilter { "$Object" -like '*-ConfigFile*' }
    }

    It 'does not show the menu in a session that cannot answer it' {
      Mock Test-InteractiveConsole { $false }
      { Invoke-WinEns } | Should -Throw -ErrorId 'WinEns.Exit'
      Should -Invoke Lock-WinEnsRun -Times 0 -Exactly
      Should -Invoke Write-Host -ParameterFilter { "$Object" -like '*-Action*' }
    }

    It 'does not run while another execution holds the mutex' {
      Mock Lock-WinEnsRun { $false }
      { Invoke-WinEns -Action Test -ProfileName 'Media_Estandar' } | Should -Throw -ErrorId 'WinEns.Exit'
      Should -Invoke Get-WinEnsMachineId -Times 0 -Exactly
      Should -Invoke Write-Host -ParameterFilter { "$Object" -like '*otra ejecución*' }
    }

    It 'releases the mutex when the execution ends with an unexpected error' {
      Mock Get-WinEnsMachineId { throw 'boom' }
      { Invoke-WinEns -Action Test -ProfileName 'Media_Estandar' } | Should -Throw '*boom*'
      Should -Invoke Unlock-WinEnsRun -Times 1 -Exactly
    }
  }

  Describe 'Lock-WinEnsRun' {
    AfterEach { Unlock-WinEnsRun }

    It 'takes and releases the mutex of the tool' {
      $name = "Local\win-ens-test-$([guid]::NewGuid().ToString('N'))"
      Lock-WinEnsRun -Name $name | Should -BeTrue
      $script:RunMutex | Should -Not -BeNullOrEmpty
      Unlock-WinEnsRun
      $script:RunMutex | Should -BeNullOrEmpty
      Lock-WinEnsRun -Name $name | Should -BeTrue
    }

    It 'refuses to run while another thread holds the mutex' {
      $name = "Local\win-ens-test-$([guid]::NewGuid().ToString('N'))"
      $ready = [System.Threading.ManualResetEvent]::new($false)
      $done = [System.Threading.ManualResetEvent]::new($false)
      $holder = [powershell]::Create()
      $null = $holder.AddScript({
          param($Name, $Ready, $Done)
          $mutex = [System.Threading.Mutex]::new($true, $Name)
          $null = $Ready.Set()
          $null = $Done.WaitOne(30000)
          $mutex.ReleaseMutex()
          $mutex.Dispose()
        }).AddArgument($name).AddArgument($ready).AddArgument($done)
      $handle = $holder.BeginInvoke()
      try {
        $ready.WaitOne(30000) | Should -BeTrue
        Lock-WinEnsRun -Name $name | Should -BeFalse
        $script:RunMutex | Should -BeNullOrEmpty
      }
      finally {
        $null = $done.Set()
        $null = $holder.EndInvoke($handle)
        $holder.Dispose()
        $ready.Dispose()
        $done.Dispose()
      }
    }
  }

  Describe 'End of an execution' {
    BeforeEach {
      Mock Save-GlobalInfo {}
      Mock Show-Error {}
      Mock Close-WinEnsRun {}
      Mock Write-WinEnsRunEndEvent {}
      $script:Config = $null
      $script:Info = New-TestInfo
    }

    It 'keeps Info.Error as a list when an error is fatal (<Case>)' -ForEach @(
      @{ Case = 'no previous errors'; Previous = @(); Expected = @('boom') }
      @{ Case = 'an empty text of version 2.0.0'; Previous = ''; Expected = @('boom') }
      @{ Case = 'previous non-fatal errors'; Previous = @('first'); Expected = @('first', 'boom') }
    ) {
      Mock Exit-WinEnsRun { throw "EXIT:$Code" }
      $script:Info.Error = $Previous
      { Exit-WithError 'boom' } | Should -Throw 'EXIT:1'
      , $script:Info.Error | Should -BeOfType [System.Array]
      @($script:Info.Error) | Should -Be $Expected
    }

    It 'adds non-fatal errors to the list and continues' {
      $script:Config = [ordered]@{ StopOnProfileError = $false }
      $script:Info.Profile = [PSCustomObject]@{ Status = 'Running' }
      Exit-WithError 'first'
      Exit-WithError 'second'
      @($script:Info.Error) | Should -Be @('first', 'second')
    }

    It 'writes the end event before closing the files' {
      { Exit-WinEnsRun -Code 2 } | Should -Throw -ErrorId 'WinEns.Exit'
      Should -Invoke Write-WinEnsRunEndEvent -Times 1 -Exactly -ParameterFilter { $Code -eq 2 }
      Should -Invoke Close-WinEnsRun -Times 1 -Exactly
    }

    It 'records an interrupted execution and closes its files' {
      $script:Info.Profile = [PSCustomObject]@{ Status = 'Running' }
      $script:LogWriter = 'open'
      try {
        Close-InterruptedWinEnsRun
      }
      finally {
        $script:LogWriter = $null
      }
      $script:Info.Profile.Status | Should -Be 'Interrupted'
      @($script:Info.Error) | Should -Contain 'La ejecución se ha interrumpido.'
      Should -Invoke Write-WinEnsRunEndEvent -Times 1 -Exactly -ParameterFilter { $Code -eq 1 -and $Result -eq 'Interrumpida' }
      Should -Invoke Close-WinEnsRun -Times 1 -Exactly
    }

    It 'does nothing when the execution already ended normally' {
      $script:LogWriter = $null
      $script:InfoWriter = $null
      Close-InterruptedWinEnsRun
      Should -Invoke Close-WinEnsRun -Times 0 -Exactly
      Should -Invoke Write-WinEnsRunEndEvent -Times 0 -Exactly
    }
  }

  Describe 'Windows Event Log' {
    BeforeEach {
      $script:EventEntries = New-Object System.Collections.Generic.List[object]
      Mock Register-WinEnsEventSource { $true }
      Mock Write-WinEnsEventEntry { $script:EventEntries.Add([PSCustomObject]@{ Message = $Message; EntryType = $EntryType; EventId = $EventId }) }
      Mock Show-Info {}
      Mock Show-Warning {}
      $script:Info = New-TestInfo -Action 'Set'
      $script:EventLogRun = $null
    }

    It 'does not write an end event if no start event was written' {
      Write-WinEnsRunEndEvent -Code 0
      $script:EventEntries.Count | Should -Be 0
    }

    It 'writes the start and end of an action with exit code <Code>' -ForEach @(
      @{ Code = 0; EventId = 1001; EntryType = 'Information' }
      @{ Code = 2; EventId = 1002; EntryType = 'Warning' }
      @{ Code = 3; EventId = 1003; EntryType = 'Error' }
      @{ Code = 1; EventId = 1003; EntryType = 'Error' }
    ) {
      Write-WinEnsRunStartEvent -ProfileName 'Media_Estandar'
      Write-WinEnsRunEndEvent -Code $Code
      $script:EventEntries.Count | Should -Be 2
      $start = $script:EventEntries[0]
      $start.EventId | Should -Be 1000
      $start.Message | Should -BeLike '*Adecuación (Set)*Media_Estandar*'
      $start.Message | Should -BeLike '*PC-TEST\admin (S-1-5-21-1-2-3-500)*'
      $end = $script:EventEntries[1]
      $end.EventId | Should -Be $EventId
      $end.EntryType | Should -Be $EntryType
      $end.Message | Should -BeLike "*código de salida $Code*"
      $end.Message | Should -BeLike '*No cumplen: 4*'
      $end.Message | Should -BeLike '*Excepciones: 2*'
      $end.Message | Should -BeLike '*Equipo: PC-TEST*'
      $script:EventLogRun | Should -BeNullOrEmpty
    }

    It 'records the backup of a restore' {
      $script:Info.Action = 'Restore'
      Write-WinEnsRunStartEvent -ProfileName 'Media_Estandar' -BackupName '2026-12-01_10-00-00_Media_Estandar'
      Write-WinEnsRunEndEvent -Code 0
      $script:EventEntries[0].Message | Should -BeLike '*Restauración*2026-12-01_10-00-00_Media_Estandar*'
      $script:EventEntries[1].Message | Should -BeLike '*2026-12-01_10-00-00_Media_Estandar*'
    }

    It 'never stops the execution when the Event Log cannot be written' {
      Mock Write-WinEnsEventEntry { throw 'Acceso denegado' }
      { Write-WinEnsRunStartEvent -ProfileName 'Media_Estandar' } | Should -Not -Throw
      { Write-WinEnsRunEndEvent -Code 0 } | Should -Not -Throw
      Should -Invoke Show-Warning -Times 2 -Exactly
    }

    It 'does not write events when the source cannot be registered' {
      Mock Register-WinEnsEventSource { $false }
      Write-WinEnsRunStartEvent -ProfileName 'Media_Estandar'
      Should -Invoke Write-WinEnsEventEntry -Times 0 -Exactly
    }
  }

  Describe 'Get-NonCompliantPolicyCount' {
    It 'does not count justified exceptions nor policies that do not apply' {
      $script:GroupMetaStore = [ordered]@{ G = [PSCustomObject]@{ ShouldExecute = $true; Initialized = $true } }
      $script:PolicyMetaStore = [ordered]@{
        G = [ordered]@{
          NonCompliant     = [PSCustomObject]@{ Initialized = $true; IsValid = $false }
          Justified        = [PSCustomObject]@{ Initialized = $true; IsValid = $false; Exception = [PSCustomObject]@{ HasValue = $false } }
          AlternativeValue = [PSCustomObject]@{ Initialized = $true; IsValid = $false; Exception = [PSCustomObject]@{ HasValue = $true } }
          NotApplicable    = [PSCustomObject]@{ Initialized = $true; IsValid = $false; NotApplicable = 'Sin efecto en equipo independiente' }
          Compliant        = [PSCustomObject]@{ Initialized = $true; IsValid = $true }
          NotInitialized   = [PSCustomObject]@{ Initialized = $false; IsValid = $false }
        }
      }
      Get-NonCompliantPolicyCount | Should -Be 2
    }
  }

  Describe 'Complete-Execution' {
    BeforeEach {
      Mock Save-GlobalInfo {}
      Mock Show-Info { $script:InfoMessages.Add($Message) }
      Mock Show-Warning { $script:Warnings.Add($Message) }
      Mock Show-Success {}
      Mock Show-Error {}
      Mock Set-PendingRestartMarker {}
      Mock Exit-WinEnsRun { throw "EXIT:$Code" }
      Mock Exit-WithError { throw 'EXIT:1' }
      Mock Write-Host {}
      $script:InfoMessages = New-Object System.Collections.Generic.List[string]
      $script:Warnings = New-Object System.Collections.Generic.List[string]
      $script:Config = $null
      $script:GroupMetaStore = [ordered]@{}
      $script:PolicyMetaStore = [ordered]@{}
      $script:PendingRestartPath = Join-Path $TestDrive 'pending-restart.json'
      $script:Info = New-TestInfo
      $script:Info.Profile = [PSCustomObject]@{ Name = 'Media_Estandar'; Status = 'Completed'; Groups = @() }
    }

    It 'accepts a profile completed with non-fatal errors and ends with 3' {
      $script:Info.Profile.Status = 'CompletedWithErrors'
      $script:Info.Error = @('error no fatal')
      Get-TestExitCode | Should -Be 3
    }

    It 'ends with an error when the profile did not run to the end (<Status>)' -ForEach @(
      @{ Status = 'Skipped' }
      @{ Status = 'Interrupted' }
    ) {
      $script:Info.Profile.Status = $Status
      Get-TestExitCode | Should -Be 1
      Should -Invoke Exit-WithError -Times 1 -Exactly
    }

    It 'ends with 2 when policies were skipped because they are missing from config.json (<Case>)' -ForEach @(
      @{ Case = 'Test'; Action = 'Test'; WhatIf = $false; Planned = 0 }
      @{ Case = 'Set'; Action = 'Set'; WhatIf = $false; Planned = 1 }
      @{ Case = 'Set -WhatIf'; Action = 'Set'; WhatIf = $true; Planned = 0 }
    ) {
      $script:Info.Action = $Action
      $script:Info.WhatIf = $WhatIf
      $script:Info.PlannedChanges = $Planned
      $script:Info.NotConfigured = @('OP_EXP_2/Nueva_Politica')
      Get-TestExitCode | Should -Be 2
      $script:Warnings | Where-Object { $_ -like '*OP_EXP_2/Nueva_Politica*' } | Should -Not -BeNullOrEmpty
    }

    It 'ends with 0 when nothing was skipped' {
      Get-TestExitCode | Should -Be 0
    }

    It 'lists the services that keep running until the computer restarts' {
      $script:Info.Action = 'Set'
      $script:Info | Add-Member -NotePropertyName ServicesPendingRestart -NotePropertyValue @('Spooler', 'RemoteRegistry') -Force
      Get-TestExitCode | Out-Null
      $script:Warnings | Where-Object { $_ -like '*Spooler, RemoteRegistry*' } | Should -Not -BeNullOrEmpty
    }

    It 'adds to the CSV file the policies that printed no row, only in a Test (<Action>)' -ForEach @(
      @{ Action = 'Test'; Times = 1 }
      @{ Action = 'Set'; Times = 0 }
    ) {
      Mock Write-UncheckedPolicyCsvRows {}
      $script:Info.Action = $Action
      Get-TestExitCode | Out-Null
      Should -Invoke Write-UncheckedPolicyCsvRows -Times $Times -Exactly -ParameterFilter { $ProfileName -eq 'Media_Estandar' }
    }

    It 'ignores the configuration in a restore' {
      $script:Info.Action = 'Restore'
      $script:Info.NotConfigured = @('OP_EXP_2/Nueva_Politica')
      Get-TestExitCode | Should -Be 0
    }

    It 'shows the summary of a restore' {
      $script:Info.Action = 'Restore'
      $script:Info.AppliedChanges = 2
      $script:Info.PlannedChanges = 2
      $script:Info.ManualActions = @([PSCustomObject]@{ Group = 'G'; Policy = 'P5'; Reason = 'x' })
      $script:Info.Profile.Groups = @(
        [PSCustomObject]@{ Name = 'G'; Status = 'Completed'; Policies = @(
            [PSCustomObject]@{ Name = 'P1'; Status = 'Restore' }
            [PSCustomObject]@{ Name = 'P2'; Status = 'Restore' }
            [PSCustomObject]@{ Name = 'P3'; Status = 'Compliant' }
            [PSCustomObject]@{ Name = 'P4'; Status = 'Skipped' }
            [PSCustomObject]@{ Name = 'P5'; Status = 'Skipped' }
          )
        }
      )
      Get-TestExitCode | Should -Be 3
      $summary = $script:InfoMessages | Where-Object { $_ -like '*Resumen de la restauración*' }
      $summary | Should -BeLike '*2 valor(es) restaurado(s), 1 política(s) ya tenían el valor de la copia, 2 omitida(s), 1 con acción manual pendiente*'
    }

    It 'records the pending restart after a change, without changing the restart pending when the execution started' {
      $script:Info.Action = 'Set'
      $script:Info.PlannedChanges = 3
      Get-TestExitCode | Should -Be 0
      Should -Invoke Set-PendingRestartMarker -Times 1 -Exactly -ParameterFilter { $ProfileName -eq 'Media_Estandar' -and $Action -eq 'Set' }
      $script:Info.PendingRestart | Should -BeNullOrEmpty
    }
  }

  Describe 'Select-ExecuteProfile' {
    BeforeEach {
      $script:HostLines = New-Object System.Collections.Generic.List[string]
      Mock Write-Host { $script:HostLines.Add("$Object") }
      Mock Get-ChildItem { [PSCustomObject]@{ Name = 'Media_Estandar' } }
      # The manifests of the repository are not read: the profile is neither legacy nor has a notice
      Mock Test-ProfileLegacy { $false }
      Mock Get-ProfileManifestHeader { $null }
      Mock Exit-WithError { throw "EXITERR:$Message" }
      Mock Read-MenuIndex { $null }
      Mock Invoke-Profile {}
      Mock Complete-Execution {}
      Mock Write-WinEnsRunStartEvent {}
      Mock Get-PendingRestartMarker { $null }
      Mock Show-Warning {}
      Mock Show-Info {}
      Mock Invoke-SystemChecks {
        [PSCustomObject]@{
          Version    = $null
          Support    = [PSCustomObject]@{ Status = 'Unsupported'; Release = 'Windows 11 23H2'; EndDate = [datetime]'2026-11-10'; Message = 'Sin soporte' }
          Management = $null
        }
      }
      $script:Config = $null
      $script:Paths.LogsFolder = $TestDrive
      $script:PendingRestartPath = Join-Path $TestDrive 'pending-restart.json'
      $script:Info = New-TestInfo
      $script:Cli.Action = 'Test'
      $script:Cli.ProfileName = ''
    }

    AfterEach {
      Close-WinEnsRun
    }

    It 'fails instead of showing the menu when -ProfileName is missing in a non-interactive execution' {
      { Select-ExecuteProfile } | Should -Throw 'EXITERR:*-ProfileName*'
      Should -Invoke Read-MenuIndex -Times 0 -Exactly
      Should -Invoke Invoke-Profile -Times 0 -Exactly
    }

    It 'shows the guide of each profile in the menu' {
      $script:Cli.Action = ''
      Mock Get-ProfileMenuLabel { ' (categoría MEDIA, información USO OFICIAL)' }
      Select-ExecuteProfile
      $script:HostLines | Where-Object { $_ -like '*Media_Estandar (categoría MEDIA, información USO OFICIAL)*' } | Should -Not -BeNullOrEmpty
      $script:HostLines | Where-Object { $_ -like '*todo el sistema de información*' } | Should -Not -BeNullOrEmpty
      Should -Invoke Invoke-Profile -Times 0 -Exactly
    }

    It 'writes the support of Windows to the CSV file and the start event before running the profile' {
      $script:Cli.ProfileName = 'Media_Estandar'
      $script:Config = [ordered]@{ SaveResultsAsCSV = $true }
      Select-ExecuteProfile
      Close-WinEnsRun
      $lines = @(Get-Content -LiteralPath (Join-Path $TestDrive '2026-12-09_10-00-00_Media_Estandar.csv') -Encoding UTF8)
      $lines.Count | Should -Be 2
      $lines[1] | Should -BeLike '*Windows_Support*'
      $lines[1] | Should -BeLike '*op.exp.4*'
      $lines[1] | Should -BeLike '*Windows 11 23H2*'
      Should -Invoke Write-WinEnsRunStartEvent -Times 1 -Exactly -ParameterFilter { $ProfileName -eq 'Media_Estandar' }
      Should -Invoke Invoke-Profile -Times 1 -Exactly
    }

    It 'announces a pending restart before a Test' {
      $script:Cli.ProfileName = 'Media_Estandar'
      Mock Get-PendingRestartMarker { [PSCustomObject]@{ TimeUtc = [datetime]::new(2026, 12, 8, 9, 0, 0, [DateTimeKind]::Utc); ProfileName = 'Media_Estandar'; Action = 'Set' } }
      Select-ExecuteProfile
      Should -Invoke Show-Warning -ParameterFilter { $Message -like '*no se ha reiniciado*' }
    }
  }

  Describe 'Restore-Backup' {
    BeforeEach {
      Mock Write-Host {}
      Mock Show-Info {}
      Mock Show-Warning {}
      Mock Show-Error {}
      Mock Exit-WithError { throw "EXITERR:$Message" }
      Mock Read-MenuIndex { throw 'the menu must not be shown' }
      Mock Invoke-Profile {}
      Mock Complete-Execution {}
      Mock Write-WinEnsRunStartEvent {}
      Mock Get-PendingRestartMarker { $null }
      Mock Test-BackupIntegrity { [PSCustomObject]@{ Errors = @(); Warnings = @() } }
      $script:TestBackup = [PSCustomObject]@{
        Name = '2026-12-01_10-00-00_Media_Estandar'; FullName = (Join-Path $TestDrive 'backup'); ProfileName = 'Media_Estandar'; Kind = 'Set'
        HasMetadata = $true; Complete = $true; PolicyCount = 3; ReadErrors = 0; MetadataError = $null
      }
      $script:TestMetadata = [PSCustomObject]@{ Complete = $true; MachineId = '6d0f4f3e-8a0c-4d65-9b8e-2f7c1a9b4e21'; ComputerName = "$env:COMPUTERNAME" }
      Mock Get-BackupList { $script:TestBackup }
      Mock Read-BackupMetadata { $script:TestMetadata }
      $script:Paths.BackupsFolder = $TestDrive
      $script:PendingRestartPath = Join-Path $TestDrive 'pending-restart.json'
      $script:Info = New-TestInfo -Action 'Restore'
      $script:Cli.Action = 'Restore'
      $script:Cli.BackupName = $script:TestBackup.Name
    }

    It 'fails instead of showing the menu when -BackupName is missing in a non-interactive execution' {
      $script:Cli.BackupName = ''
      { Restore-Backup } | Should -Throw 'EXITERR:*-BackupName*'
      Should -Invoke Invoke-Profile -Times 0 -Exactly
    }

    It 'restores a complete backup of this computer in a non-interactive execution' {
      Restore-Backup
      Should -Invoke Invoke-Profile -Times 1 -Exactly
      Should -Invoke Write-WinEnsRunStartEvent -Times 1 -Exactly -ParameterFilter { $BackupName -eq '2026-12-01_10-00-00_Media_Estandar' }
    }

    It 'refuses to restore <Case> in a non-interactive execution' -ForEach @(
      @{ Case = 'a backup without metadata'; HasMetadata = $false; Metadata = $null }
      @{ Case = 'an incomplete backup'; HasMetadata = $true; Metadata = @{ Complete = $false; MachineId = 'm' } }
      @{ Case = 'a backup that does not record its computer'; HasMetadata = $true; Metadata = @{ Complete = $true } }
    ) {
      $script:TestBackup.HasMetadata = $HasMetadata
      $script:TestMetadata = $Metadata
      { Restore-Backup } | Should -Throw 'EXITERR:*no interactiva*'
      Should -Invoke Invoke-Profile -Times 0 -Exactly
    }

    It 'asks before restoring a backup without metadata in an interactive execution' {
      $script:Cli.Action = ''
      $script:Info.Interactive = $true
      $script:TestBackup.HasMetadata = $false
      Mock Confirm-Execution { $false }
      Restore-Backup
      Should -Invoke Confirm-Execution -Times 1 -Exactly
      Should -Invoke Invoke-Profile -Times 0 -Exactly
    }

    It 'shows the warnings of the integrity check, such as a backup created on a computer with another name' {
      # Test-BackupIntegrity detects the other name (BackupStore.Tests); Restore-Backup shows its warning once
      $script:TestMetadata = @{ Complete = $true; MachineId = 'm'; ComputerName = 'OTRO-EQUIPO-DE-PRUEBA' }
      Mock Test-BackupIntegrity { [PSCustomObject]@{ Errors = @(); Warnings = @("La copia se creó en un equipo con otro nombre ('OTRO-EQUIPO-DE-PRUEBA').") } }
      Restore-Backup
      Should -Invoke Show-Warning -Times 1 -Exactly -ParameterFilter { $Message -like '*OTRO-EQUIPO-DE-PRUEBA*' }
      Should -Invoke Invoke-Profile -Times 1 -Exactly
    }
  }

  Describe 'Show-RestoreChanges' {
    BeforeEach {
      $script:InfoMessages = New-Object System.Collections.Generic.List[string]
      Mock Show-Header3Lines {}
      Mock Show-Info { $script:InfoMessages.Add($Message) }
      Mock Write-Host {}
    }

    It 'shows the current value and the value of the backup of each planned policy' {
      $script:GroupMetaStore = [ordered]@{
        G = [PSCustomObject]@{
          Planned = [ordered]@{ P1 = $true; P2 = $true; P3 = $true }
          Backup  = [ordered]@{
            P1 = 5
            P2 = [ordered]@{ WinEnsBackupEntry = 3; Value = 'abc'; Exists = $true }
            P3 = [ordered]@{ WinEnsBackupEntry = 3; Value = $null; Exists = $false }
            P4 = 9
          }
        }
      }
      $script:PolicyMetaStore = [ordered]@{
        G = [ordered]@{
          P1 = [PSCustomObject]@{ CurrentValue = 1 }
          P2 = [PSCustomObject]@{ CurrentValue = 'xyz' }
          P3 = [PSCustomObject]@{ CurrentValue = 0 }
          P4 = [PSCustomObject]@{ CurrentValue = 9 }
        }
      }
      Show-RestoreChanges -ProfileName 'Media_Estandar' -Groups @([PSCustomObject]@{ Name = 'G' }) | Should -Be 3
      $script:InfoMessages | Should -Contain '[G] [P1] valor actual: 1 -> valor de la copia: 5'
      $script:InfoMessages | Should -Contain '[G] [P2] valor actual: xyz -> valor de la copia: abc'
      $script:InfoMessages | Should -Contain '[G] [P3] valor actual: 0 -> valor de la copia: (no definido)'
      $script:InfoMessages | Where-Object { $_ -like '*[[]P4]*' } | Should -BeNullOrEmpty
    }
  }

  Describe 'Format-RestoreValue' {
    It 'shows <Case>' -ForEach @(
      @{ Case = 'a missing value'; Value = $null; Expected = 'N/A' }
      @{ Case = 'an empty text'; Value = ''; Expected = '(vacío)' }
      @{ Case = 'a list'; Value = @('*S-1-5-32-544', '*S-1-5-32-545'); Expected = '*S-1-5-32-544, *S-1-5-32-545' }
      @{ Case = 'a number'; Value = 4096; Expected = '4096' }
      @{ Case = 'a value of a backup entry'; Value = @{ WinEnsBackupEntry = 3; Value = 1; Exists = $true }; Expected = '1' }
      @{ Case = 'a setting that did not exist'; Value = @{ WinEnsBackupEntry = 3; Value = $null; Exists = $false }; Expected = '(no definido)' }
      @{ Case = 'the value of each user profile'; Value = [ordered]@{ WinEnsBackupEntry = 3; Format = 'PerUser'; Path = 'HKCU:\X'; Property = 'P'; Profiles = [ordered]@{ 'S-1-5-21-1-2-3-1001' = @{ Value = '1'; Exists = $true; Kind = 'String' }; Default = @{ Value = $null; Exists = $false; Kind = 'String' } } }; Expected = 'S-1-5-21-1-2-3-1001: 1; Default: (no definido)' }
    ) {
      Format-RestoreValue -Value $Value | Should -BeExactly $Expected
    }

    It 'shortens long values' {
      (Format-RestoreValue -Value ('x' * 500)).Length | Should -Be 200
    }
  }

  Describe 'Initialize-WinEnsDataFolder' {
    BeforeEach {
      Mock Show-Info {}
      Mock Show-Warning {}
      Mock Set-DataFolderAcl {}
    }

    It 'creates the folder and protects it when its permissions are not the protected ones' {
      Mock Test-DataFolderAcl { $false }
      $path = Join-Path $TestDrive 'data-new'
      Initialize-WinEnsDataFolder -Path $path
      Test-Path -LiteralPath $path -PathType Container | Should -BeTrue
      Should -Invoke Set-DataFolderAcl -Times 1 -Exactly -ParameterFilter { $Path -eq (Join-Path $TestDrive 'data-new') }
    }

    It 'does not change permissions that are already protected' {
      Mock Test-DataFolderAcl { $true }
      Initialize-WinEnsDataFolder -Path (Join-Path $TestDrive 'data-protected')
      Should -Invoke Set-DataFolderAcl -Times 0 -Exactly
    }

    It 'only warns when the permissions cannot be changed' {
      Mock Test-DataFolderAcl { $false }
      Mock Set-DataFolderAcl { throw 'Acceso denegado' }
      { Initialize-WinEnsDataFolder -Path (Join-Path $TestDrive 'data-denied') } | Should -Not -Throw
      Should -Invoke Show-Warning -Times 1 -Exactly
    }
  }

  Describe 'Log retention' {
    BeforeEach {
      Mock Show-Info {}
      Mock Show-Warning {}
    }

    It 'reads LogRetentionDays (<Case>)' -ForEach @(
      @{ Case = 'a number of days'; Config = [ordered]@{ LogRetentionDays = 30 }; Expected = 30 }
      @{ Case = 'a text with a number'; Config = [ordered]@{ LogRetentionDays = '10' }; Expected = 10 }
      @{ Case = '0, the default'; Config = [ordered]@{ LogRetentionDays = 0 }; Expected = 0 }
      @{ Case = 'a negative number'; Config = [ordered]@{ LogRetentionDays = -5 }; Expected = 0 }
      @{ Case = 'a configuration without the key'; Config = [ordered]@{}; Expected = 0 }
    ) {
      $script:Config = $Config
      Get-LogRetentionDays | Should -Be $Expected
    }

    It 'removes only the old files of the logs folder' {
      $folder = Join-Path $TestDrive 'logs-retention'
      New-Item -Path $folder -ItemType Directory | Out-Null
      $old = (Get-Date).AddDays(-10)
      foreach ($name in @('2026-11-01_10-00-00.log', 'pending-restart.json', '2026-12-09_10-00-00.log')) {
        Set-Content -LiteralPath (Join-Path $folder $name) -Value 'x'
        (Get-Item -LiteralPath (Join-Path $folder $name)).LastWriteTime = $old
      }
      Set-Content -LiteralPath (Join-Path $folder '2026-12-08_10-00-00.log') -Value 'x'
      Remove-ExpiredLogFiles -Folder $folder -Days 7 -KeepPrefix '2026-12-09_10-00-00' | Should -Be 1
      Test-Path -LiteralPath (Join-Path $folder '2026-11-01_10-00-00.log') | Should -BeFalse
      Test-Path -LiteralPath (Join-Path $folder 'pending-restart.json') | Should -BeTrue
      Test-Path -LiteralPath (Join-Path $folder '2026-12-09_10-00-00.log') | Should -BeTrue
      Test-Path -LiteralPath (Join-Path $folder '2026-12-08_10-00-00.log') | Should -BeTrue
    }

    It 'never removes anything when the retention is 0' {
      $folder = Join-Path $TestDrive 'logs-keep'
      New-Item -Path $folder -ItemType Directory | Out-Null
      $file = Join-Path $folder '2020-01-01_10-00-00.log'
      Set-Content -LiteralPath $file -Value 'x'
      (Get-Item -LiteralPath $file).LastWriteTime = (Get-Date).AddYears(-5)
      Remove-ExpiredLogFiles -Folder $folder -Days 0 | Should -Be 0
      Test-Path -LiteralPath $file | Should -BeTrue
    }
  }

  Describe 'Files and folders of an execution' {
    BeforeEach {
      Mock Show-Info {}
      Mock Start-Sleep {}
    }

    It 'returns a timestamp whose log does not exist yet' {
      $folder = Join-Path $TestDrive 'logs-timestamp'
      New-Item -Path $folder -ItemType Directory | Out-Null
      New-WinEnsRunTimestamp -LogsFolder $folder | Should -Match '\A\d{4}-\d{2}-\d{2}_\d{2}-\d{2}-\d{2}\z'
      Should -Invoke Start-Sleep -Times 0 -Exactly
    }

    It 'waits for a new timestamp when the log of the current one exists' {
      $script:Probe = 0
      Mock Test-Path { ($script:Probe++) -lt 1 }
      New-WinEnsRunTimestamp -LogsFolder $TestDrive | Should -Not -BeNullOrEmpty
      Should -Invoke Start-Sleep -Times 1 -Exactly
    }

    It 'removes only the temporary folders of previous executions' {
      $temp = Join-Path $TestDrive 'Temp'
      $stale = Join-Path $temp '2026-12-01_10-00-00_1234'
      $current = Join-Path $temp '2026-12-09_10-00-00_5678'
      $other = Join-Path $temp 'other'
      foreach ($path in @($stale, $current, $other)) { New-Item -Path $path -ItemType Directory -Force | Out-Null }
      Set-Content -LiteralPath (Join-Path $stale 'secpol.inf') -Value 'x'
      Clear-StaleTempFolders -TempRoot $temp -Keep $current
      Test-Path -LiteralPath $stale | Should -BeFalse
      Test-Path -LiteralPath $current | Should -BeTrue
      Test-Path -LiteralPath $other | Should -BeTrue
    }

    It 'records a pending restart as ISO 8601 text, or nothing' {
      $script:Info = New-TestInfo
      Set-InfoPendingRestart -Marker ([PSCustomObject]@{ TimeUtc = [datetime]::new(2026, 12, 8, 9, 0, 0, [DateTimeKind]::Utc); ProfileName = 'P'; Action = 'Restore' })
      $script:Info.PendingRestart.TimeUtc | Should -Be '2026-12-08T09:00:00.0000000Z'
      Set-InfoPendingRestart -Marker $null
      $script:Info.PendingRestart | Should -BeNullOrEmpty
    }
  }

  Describe 'Get-ProfileMenuLabel' {
    BeforeEach {
      Mock Show-Warning {}
      Mock Test-ProfileLegacy { $false }
    }

    It 'shows the category and information of the guide of a profile' -Skip:(-not (Get-Command -Name Get-ProfileBaseline -ErrorAction SilentlyContinue)) {
      Mock Get-ProfileBaseline { [PSCustomObject]@{ Guide = 'CCN-STIC-599AB25'; Category = 'MEDIA'; Information = 'USO OFICIAL' } }
      Get-ProfileMenuLabel -ProfileName 'Media_UsoOficial' | Should -Be ' (categoría MEDIA, información USO OFICIAL, CCN-STIC-599AB25)'
    }

    It 'adds the edition of the guide when the profile has it' {
      Mock Get-ProfileBaseline { [PSCustomObject]@{ Guide = 'CCN-STIC-599AB25'; Category = 'MEDIA'; Information = 'ENS'; Edition = 'Cliente independiente' } }
      Get-ProfileMenuLabel -ProfileName 'ENS_599AB25' | Should -Be ' (categoría MEDIA, información ENS, CCN-STIC-599AB25, Cliente independiente)'
    }

    It 'shows nothing when the guide cannot be read' -Skip:(-not (Get-Command -Name Get-ProfileBaseline -ErrorAction SilentlyContinue)) {
      Mock Get-ProfileBaseline { throw 'manifest no válido' }
      Get-ProfileMenuLabel -ProfileName 'Media_UsoOficial' | Should -Be ''
      Mock Get-ProfileBaseline { $null }
      Get-ProfileMenuLabel -ProfileName 'Media_UsoOficial' | Should -Be ''
    }
  }

  Describe 'Legacy profiles in the menu' {
    BeforeEach {
      Mock Show-Warning {}
    }

    It 'marks a legacy profile with its guide, which is not repeated in the first parenthesis' {
      Mock Get-ProfileBaseline { [PSCustomObject]@{ Guide = 'CCN-STIC-599AB23'; Category = 'MEDIA'; Information = 'Estándar' } }
      Mock Test-ProfileLegacy { $true }
      Get-ProfileMenuLabel -ProfileName 'Media_Estandar' | Should -BeExactly ' (categoría MEDIA, información Estándar) (heredado, CCN-STIC-599AB23)'
    }

    It 'lists the profiles of the current guide first, then the legacy ones, each part by name' {
      Mock Test-ProfileLegacy { $ProfileName -ne 'ENS_599AB25' -and $ProfileName -ne 'Zeta' }
      $folders = @('Media_UsoOficial', 'Alta_UsoOficial', 'Zeta', 'ENS_599AB25', 'Media_Estandar') | ForEach-Object { [PSCustomObject]@{ Name = $_ } }
      $orderedList = Get-ProfileMenuOrder -Folders $folders
      @($orderedList | ForEach-Object { $_.Name }) | Should -Be @('ENS_599AB25', 'Zeta', 'Alta_UsoOficial', 'Media_Estandar', 'Media_UsoOficial')
    }

    It 'keeps a profile whose manifest cannot be read among the current ones' {
      Mock Test-ProfileLegacy { throw 'manifest no válido' }
      $orderedList = Get-ProfileMenuOrder -Folders @([PSCustomObject]@{ Name = 'B' }, [PSCustomObject]@{ Name = 'A' })
      @($orderedList | ForEach-Object { $_.Name }) | Should -Be @('A', 'B')
    }

    It 'shows the notice of the selected profile and that it is a legacy profile' {
      Mock Get-ProfileManifestHeader { [PSCustomObject]@{ Baseline = [PSCustomObject]@{ Guide = 'CCN-STIC-599AB23' }; Legacy = $true; Notice = 'Usa el perfil ENS_599AB25 en los equipos nuevos.' } }
      Show-ProfileSelectionNotice -ProfileName 'Media_Estandar'
      Should -Invoke Show-Warning -Times 1 -Exactly -ParameterFilter { $Message -like '*perfil heredado de la guía CCN-STIC-599AB23*' }
      Should -Invoke Show-Warning -Times 1 -Exactly -ParameterFilter { $Message -eq '[Media_Estandar] Usa el perfil ENS_599AB25 en los equipos nuevos.' }
    }

    It 'shows nothing for a current profile without notice' {
      Mock Get-ProfileManifestHeader { [PSCustomObject]@{ Baseline = $null; Legacy = $false; Notice = '' } }
      Show-ProfileSelectionNotice -ProfileName 'ENS_599AB25'
      Should -Invoke Show-Warning -Times 0 -Exactly
    }
  }

  Describe 'Format-RestoreValue with the policy types added in 3.0.0' {
    It 'shows <Case>' -ForEach @(
      @{ Case = 'the setting of an audit subcategory'; Value = @{ WinEnsBackupEntry = 3; Exists = $true; Value = 1; SubcategoryGuid = '{0CCE9215-69AE-11D9-BED3-505054503030}' }; Meta = $null; Expected = 'Aciertos' }
      @{ Case = 'the components of a backup'; Value = @{ WinEnsBackupEntry = 3; Exists = $true; Value = @(@{ Scope = 'Provisioned'; Name = 'Microsoft.BingNews'; FullName = 'x' }, @{ Scope = 'Feature'; Name = 'SMB1Protocol'; FullName = 'SMB1Protocol' }) }; Meta = $null; Expected = 'Microsoft.BingNews (aprovisionado), SMB1Protocol (característica)' }
      @{ Case = 'a single component read from JSON'; Value = [PSCustomObject]@{ WinEnsBackupEntry = 3; Exists = $true; Value = [PSCustomObject]@{ Scope = 'Capability'; Name = 'App.Support.QuickAssist'; FullName = 'App.Support.QuickAssist~~~~0.0.1.0' } }; Meta = $null; Expected = 'App.Support.QuickAssist (capacidad)' }
      @{ Case = 'components that were absent'; Value = @{ WinEnsBackupEntry = 3; Exists = $false; Value = @() }; Meta = @{ Type = 'WindowsComponent'; ComparisonMethod = 'Absent' }; Expected = '(ninguno)' }
      @{ Case = 'the DACL of a file as it is'; Value = @{ WinEnsBackupEntry = 3; Path = 'C:\x'; Exists = $true; Value = 'O:BAG:SYD:(A;;FA;;;SY)' }; Meta = $null; Expected = 'O:BAG:SYD:(A;;FA;;;SY)' }
      @{ Case = 'the current setting of an audit subcategory'; Value = 'SuccessAndFailure'; Meta = @{ Type = 'AuditSubcategory'; ComparisonMethod = 'AuditSetting' }; Expected = 'Aciertos y errores' }
      @{ Case = 'the components that are present now'; Value = @('Microsoft.BingNews', 'Microsoft.BingWeather'); Meta = @{ Type = 'WindowsComponent'; ComparisonMethod = 'Absent' }; Expected = 'Microsoft.BingNews, Microsoft.BingWeather' }
      @{ Case = 'no component present now'; Value = @(); Meta = @{ Type = 'WindowsComponent'; ComparisonMethod = 'Absent' }; Expected = '(ninguno)' }
    ) {
      $policyMetaValue = if ($null -ne $Meta) { [PSCustomObject]$Meta } else { $null }
      Format-RestoreValue -Value $Value -PolicyMeta $policyMetaValue | Should -BeExactly $Expected
    }
  }
}
