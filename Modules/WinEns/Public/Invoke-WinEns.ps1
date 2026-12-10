###############################################################################
# Invoke-WinEns.ps1
# Runs the tool: prepares the execution (information, folders, logs and
# configuration) and then runs the requested action or the interactive menu.
# It never returns normally: every execution ends with the 'WinEns.Exit' error
# thrown by Exit-WinEnsRun, which carries the exit code (see Main.ps1):
#   0 = execution completed (and, in Test, every policy complies)
#   1 = error or cancelled
#   2 = completed, but something is still pending: policies that do not comply (Test), changes that would be
#       applied (-Simulate), manual actions that the tool did not perform (Set), or policies and groups that were
#       skipped because they are missing from the configuration (Test and Set)
#   3 = the action (Test, -Simulate, Set or Restore) completed with errors (only when StopOnProfileError is
#       disabled), or Restore completed but some policies could not be restored
###############################################################################

function Invoke-WinEns {
  [CmdletBinding()]
  param(
    [Parameter()]
    [ValidateSet('Test', 'Set', 'Restore', 'RestoreLast')]
    [string]$Action,
    [Parameter()]
    [string]$ProfileName,
    [Parameter()]
    [string]$BackupName,
    # Relative to the folder of the tool: a file outside it is not covered by its permission check
    [Parameter()]
    [string]$ConfigFile = "config.json",
    [Parameter()]
    [switch]$Quiet,
    [Parameter()]
    [switch]$Simulate,
    [Parameter()]
    [switch]$Force
  )

  # Every execution starts from a clean state, even if a previous one ran in the same session
  Reset-WinEnsState
  # ISO 8601 with the offset of the local time zone (ENS op.exp.8)
  $startTime = (Get-Date).ToString('o')

  # -Simulate simulates the application of a profile (Main.ps1 already checks it for -WhatIf)
  if ($Simulate) {
    if (-not $Action) {
      $Action = 'Set'
    }
    elseif ($Action -ne 'Set') {
      Write-Host "-WhatIf solo se puede usar para simular la aplicación de un perfil (-Action Set)." -ForegroundColor Red
      Exit-WinEnsRun -Code 1
    }
  }

  # Options of this execution
  $script:Cli.Action = "$Action"
  $script:Cli.ProfileName = "$ProfileName"
  $script:Cli.BackupName = "$BackupName"
  $script:Cli.ConfigFile = "$ConfigFile"
  $script:Cli.Quiet = [bool]$Quiet
  $script:Cli.WhatIf = [bool]$Simulate
  $script:Cli.Force = [bool]$Force

  # Without -Action the tool shows its menu and waits for the user: a session that cannot answer (a scheduled task, a
  # management agent, redirected input) would wait forever
  if (-not $Action -and -not (Test-InteractiveConsole)) {
    Write-Host "La sesión no es interactiva: indica la acción con -Action (Test, Set, Restore o RestoreLast) y, según la acción, -ProfileName o -BackupName." -ForegroundColor Red
    Exit-WinEnsRun -Code 1
  }

  $root = Get-WinEnsRoot

  # The configuration file must be inside the folder of the tool, whose permissions have been checked
  try {
    $null = Resolve-ToolRelativePath -Root $root -Path $script:Cli.ConfigFile
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Write-Host "El parámetro -ConfigFile no es válido: $($_.Exception.Message)" -ForegroundColor Red
    Exit-WinEnsRun -Code 1
  }

  # Only one execution at a time: two of them would change the same settings and share the temporary folder
  if (-not (Lock-WinEnsRun)) {
    Write-Host "Ya hay otra ejecución de WIN-ENS en curso en este equipo. Espera a que termine y vuelve a intentarlo." -ForegroundColor Red
    Exit-WinEnsRun -Code 1
  }

  try {
    # Identifier of the computer (64-bit view of the registry, also from a 32-bit process). It names the folders of
    # the logs and backups, so it is required
    $machineId = Get-WinEnsMachineId
    if (-not $machineId) {
      Exit-WithError "No se ha podido leer el identificador del equipo (valor MachineGuid de HKLM\SOFTWARE\Microsoft\Cryptography), necesario para guardar los registros y las copias de seguridad." -Code -1
    }

    # Check for profiles' directory and the catalog of policies
    if (-not (Test-Path "$root\Profiles")) {
      Exit-WithError "No se ha encontrado el directorio de perfiles: $root\Profiles" -Code -1
    }
    if (-not (Test-Path -LiteralPath "$root\Policies" -PathType Container)) {
      Exit-WithError "No se ha encontrado el catálogo de políticas: $root\Policies. La copia de la herramienta está incompleta: vuelve a descargarla." -Code -1
    }

    # Log directories. Logs, Backups and Temp hold names and SIDs of accounts: only SYSTEM, Administrators and the
    # account that runs the tool can read them
    $logsRoot = Join-Path $root "Logs"
    $logsFolder = Join-Path $logsRoot $machineId
    # Marker that records a Set/Restore that has not been followed by a restart yet
    $pendingRestartPath = Join-Path $logsFolder "pending-restart.json"
    $script:Paths.LogsFolder = $logsFolder
    $script:Paths.PendingRestart = $pendingRestartPath
    $script:PendingRestartPath = $pendingRestartPath

    try {
      Initialize-WinEnsDataFolder -Path $logsRoot
      if (-not (Test-Path -LiteralPath $logsFolder)) { New-Item -Path $logsFolder -ItemType Directory -ErrorAction Stop | Out-Null }
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      Exit-WithError -Message "No se ha podido crear el directorio de logs: $logsRoot. $_" -Code -1
    }

    # Object with general execution information
    $script:Info = [PSCustomObject]@{
      Timestamp      = New-WinEnsRunTimestamp -LogsFolder $logsFolder
      StartTime      = $startTime
      ToolVersion    = Get-WinEnsVersion
      MachineId      = $machineId
      ComputerName   = "$env:COMPUTERNAME"
      Operator       = Get-WinEnsOperator  # Account that runs the tool: Name and Sid
      Action         = ''
      Error          = @()    # Errors of the execution (always a list)
      Profile        = $null  # Here we will store the reference to the Info object of the profile
      WhatIf         = [bool]$Simulate
      Force          = [bool]$Force
      Interactive    = -not $Action
      ManualActions  = @()    # Policies that the tool did not (or could not) adjust and need a manual action
      PlannedChanges = 0      # Number of policies to change (Set) or to restore (Restore) in this execution
      AppliedChanges = 0      # Number of policies whose original value was actually restored (Restore)
      System         = $null  # Version and support of Windows and management of the computer (Test and Set)
      # Results of the profile, filled by its execution
      Summary        = [ordered]@{ Compliant = 0; NonCompliant = 0; NotChecked = 0; Exceptions = 0; NotApplicable = 0; ManualActions = 0; NotConfigured = 0 }
      NotConfigured  = @()    # 'Group/Policy' (or 'Group') skipped because it is missing from config.json
      PendingRestart = $null  # Restart pending since the last application or restore (TimeUtc, ProfileName, Action)
      ServicesPendingRestart = @()  # Services disabled by Set that keep running until the computer restarts
    }

    # Create log file and store its file stream and writer in module variables
    $logFilePath = Join-Path $logsFolder "$($script:Info.Timestamp).log"
    try {
      $script:LogFile = [System.IO.File]::Open($logFilePath, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::Read)
      $script:LogWriter = [System.IO.StreamWriter]::new($script:LogFile, [System.Text.Encoding]::UTF8)
      $script:LogWriter.AutoFlush = $true
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      Exit-WithError -Message "No se ha podido crear el archivo de log: $logFilePath. $_" -Code -1
    }

    # Who, where and when (ENS op.exp.8): the first line of the log
    $operator = $script:Info.Operator
    $bitness = if ([Environment]::Is64BitProcess) { '64 bits' } else { '32 bits' }
    Show-Info -Message "WIN-ENS $($script:Info.ToolVersion). Ejecución iniciada el $startTime por $($operator.Name) ($($operator.Sid)) en el equipo $($script:Info.ComputerName) (MachineId $machineId), con PowerShell $($PSVersionTable.PSVersion) de $bitness." -NoConsole

    # Create info file and store its file stream and writer in module variables
    $infoFilePath = Join-Path $logsFolder "$($script:Info.Timestamp).json"
    try {
      $script:InfoFile = [System.IO.File]::Open($infoFilePath, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::Read)
      $script:InfoWriter = [System.IO.StreamWriter]::new($script:InfoFile, [System.Text.Encoding]::UTF8)
      $script:InfoWriter.AutoFlush = $true
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      Exit-WithError -Message "No se ha podido crear el archivo de información: $infoFilePath. $_" -Code -1
    }

    # Backup directories
    $backupsRoot = Join-Path $root "Backups"
    $backupsFolder = Join-Path $backupsRoot $script:Info.MachineId
    $script:Paths.BackupsFolder = $backupsFolder

    try {
      Initialize-WinEnsDataFolder -Path $backupsRoot
      if (-not (Test-Path -LiteralPath $backupsFolder)) { New-Item -Path $backupsFolder -ItemType Directory -ErrorAction Stop | Out-Null }
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      Exit-WithError -Message "No se ha podido crear el directorio de copias de seguridad: $backupsRoot. $_"
    }

    # Temporary folder of this execution, inside Temp. Only this folder is removed at the end
    $tempRoot = Join-Path $root "Temp"
    $runTempFolder = Join-Path $tempRoot "$($script:Info.Timestamp)_$PID"
    try {
      Initialize-WinEnsDataFolder -Path $tempRoot
      if (-not (Test-Path -LiteralPath $runTempFolder)) { New-Item -Path $runTempFolder -ItemType Directory -ErrorAction Stop | Out-Null }
      $script:TempFolder = [System.IO.Path]::GetFullPath($runTempFolder)
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      Exit-WithError -Message "No se ha podido crear el directorio temporal: $runTempFolder. $_"
    }
    try {
      Clear-StaleTempFolders -TempRoot $tempRoot -Keep $script:TempFolder
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      Show-Warning "No se han podido eliminar las carpetas temporales de ejecuciones anteriores: $_" -NoConsole
    }

    Show-Header3Lines "SCRIPT PARA LA ADECUACIÓN AL ENS"
    Show-Info "WIN-ENS, versión $(Get-WinEnsVersion)."

    # Initialize configuration
    Initialize-Configuration -ConfigFile $script:Cli.ConfigFile

    # Retention of the logs, if the organisation has set one (LogRetentionDays; 0 keeps them forever)
    try {
      $null = Remove-ExpiredLogFiles -Folder $logsFolder -Days (Get-LogRetentionDays) -KeepPrefix $script:Info.Timestamp
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      Show-Warning "No se han podido eliminar los archivos de registro antiguos: $_"
    }

    # If action is already set, skip the action menu
    if ($script:Cli.Action) {
      $script:Info.Action = if ($script:Cli.Action -eq "RestoreLast") { "Restore" } else { $script:Cli.Action }
      Save-GlobalInfo
      switch ($script:Info.Action) {
        "Test" { Select-ExecuteProfile }
        "Set" { Select-ExecuteProfile }
        "Restore" { Restore-Backup }
      }
      # The functions above only return if the selection was cancelled
      Exit-WinEnsRun -Code 1
    }

    # Main loop to show the action menu and execute actions
    do {
      $choice = Show-ActionMenu
      switch ($choice) {
        "1" {
          $script:Info.Action = "Test"
          Save-GlobalInfo
          Select-ExecuteProfile
        }
        "2" {
          $script:Info.Action = "Set"
          $script:Info.WhatIf = $true
          Save-GlobalInfo
          Select-ExecuteProfile
          $script:Info.WhatIf = $false
        }
        "3" {
          $script:Info.Action = "Set"
          $script:Info.WhatIf = $false
          Save-GlobalInfo
          Select-ExecuteProfile
        }
        "4" {
          $script:Info.Action = "Restore"
          Save-GlobalInfo
          Restore-Backup
        }
        "5" {
          $script:Info.Action = "Config"
          Save-GlobalInfo
          Show-Config -ConfigFile $script:Cli.ConfigFile
        }
        "6" {
          $script:Info.Action = "Config"
          Save-GlobalInfo
          Initialize-Configuration -ConfigFile $script:Cli.ConfigFile
        }
        "7" { Exit-WinEnsRun -Code 0 }
        default {
          Write-Host "Acción no válida. Intenta de nuevo."
        }
      }
      # Every completed action ends the execution, so reaching this point means it was cancelled or it was a
      # configuration action
    } while ($true)
  }
  finally {
    # An execution that did not end through Exit-WinEnsRun (an unexpected error or Ctrl+C) is recorded as
    # interrupted and its files are closed. Then the mutex is released
    Close-InterruptedWinEnsRun
    Unlock-WinEnsRun
  }
}
