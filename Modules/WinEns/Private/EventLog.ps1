###############################################################################
# EventLog.ps1
# Summary of every Test, Set and Restore in the Windows Event Log (Application
# log, source 'WIN-ENS'): one event when the action of a profile starts and one
# when the execution ends (ENS op.exp.8: record of the activity of the
# administrators). The run JSON and the log file keep the details.
# Writing to the Event Log never stops the execution: a failure is only logged.
###############################################################################

# Source and log of the events of the tool
$script:WinEnsEventSource = 'WIN-ENS'
$script:WinEnsEventLogName = 'Application'

# Identifiers of the events
$script:WinEnsEventIds = @{
  Start   = 1000
  Success = 1001
  Pending = 1002
  Failure = 1003
}

# Registers the source of the tool in the Application log if it does not exist yet. Returns $true if the source can
# be used. Registering a source needs administrator rights (the tool always runs elevated)
function Register-WinEnsEventSource {
  try {
    if (-not [System.Diagnostics.EventLog]::SourceExists($script:WinEnsEventSource)) {
      [System.Diagnostics.EventLog]::CreateEventSource($script:WinEnsEventSource, $script:WinEnsEventLogName)
      Show-Info -Message "Se ha registrado el origen '$($script:WinEnsEventSource)' en el registro de eventos '$($script:WinEnsEventLogName)'." -NoConsole
    }
    return $true
  }
  catch {
    Show-Warning "No se ha podido registrar el origen '$($script:WinEnsEventSource)' en el registro de eventos de Windows: $_" -NoConsole
    return $false
  }
}

# Writes one event of the tool. Kept apart so that the tests can replace it
function Write-WinEnsEventEntry {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Message,
    [Parameter(Mandatory = $true)]
    [ValidateSet('Information', 'Warning', 'Error')]
    [string]$EntryType,
    [Parameter(Mandatory = $true)]
    [int]$EventId
  )
  [System.Diagnostics.EventLog]::WriteEntry($script:WinEnsEventSource, $Message, [System.Diagnostics.EventLogEntryType]$EntryType, $EventId)
}

# Registers the source if needed and writes an event. Never throws
function Write-WinEnsEvent {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Message,
    [Parameter(Mandatory = $true)]
    [ValidateSet('Information', 'Warning', 'Error')]
    [string]$EntryType,
    [Parameter(Mandatory = $true)]
    [int]$EventId
  )
  try {
    if (-not (Register-WinEnsEventSource)) { return }
    Write-WinEnsEventEntry -Message $Message -EntryType $EntryType -EventId $EventId
    Show-Info -Message "Evento $EventId escrito en el registro de eventos '$($script:WinEnsEventLogName)' (origen '$($script:WinEnsEventSource)')." -NoConsole
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Show-Warning "No se ha podido escribir en el registro de eventos de Windows: $_" -NoConsole
  }
}

# Lines that identify the execution in its events: operator, computer and start time
function Get-WinEnsEventIdentityLines {
  $operator = Get-PropertyValue $script:Info 'Operator'
  $operatorName = "$(Get-PropertyValue $operator 'Name')"
  $operatorSid = "$(Get-PropertyValue $operator 'Sid')"
  $logName = if ($script:LogFile) { Split-Path -Path "$($script:LogFile.Name)" -Leaf } else { '' }
  return @(
    "Operador: $operatorName ($operatorSid)"
    "Equipo: $(Get-PropertyValue $script:Info 'ComputerName') (MachineId $(Get-PropertyValue $script:Info 'MachineId'))"
    "Inicio de la ejecución: $(Get-PropertyValue $script:Info 'StartTime')"
    "Versión de WIN-ENS: $(Get-PropertyValue $script:Info 'ToolVersion')"
    "Registro de la ejecución: $logName"
  )
}

# Name of an action in the events
function Get-WinEnsEventActionName {
  param(
    [Parameter()]
    [string]$Action,
    [Parameter()]
    [bool]$Simulation = $false
  )
  switch ($Action) {
    'Test' { return 'Comprobación (Test)' }
    'Set' { if ($Simulation) { return 'Simulación (Set -WhatIf)' } else { return 'Adecuación (Set)' } }
    'Restore' { return 'Restauración (Restore)' }
    default { return "$Action" }
  }
}

# Writes the start event of the action of a profile and remembers it, so that the end of the execution writes the
# matching end event
function Write-WinEnsRunStartEvent {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter()]
    [string]$BackupName = ''
  )
  $action = "$(Get-PropertyValue $script:Info 'Action')"
  $whatIf = [bool](Get-PropertyValue $script:Info 'WhatIf')
  $script:EventLogRun = [PSCustomObject]@{
    Action      = $action
    WhatIf      = $whatIf
    ProfileName = $ProfileName
    BackupName  = $BackupName
  }
  $lines = @("WIN-ENS: inicio de la acción $(Get-WinEnsEventActionName -Action $action -Simulation $whatIf) con el perfil '$ProfileName'.")
  if ($BackupName) { $lines += "Copia de seguridad: $BackupName" }
  $lines += Get-WinEnsEventIdentityLines
  Write-WinEnsEvent -Message ($lines -join "`r`n") -EntryType Information -EventId $script:WinEnsEventIds.Start
}

# Counts of the execution for its end event. They come from Info.Summary (filled by the profile execution); the
# values that are missing are computed from the execution, when possible
function Get-WinEnsRunCounts {
  $summary = Get-PropertyValue $script:Info 'Summary'
  $manualActions = Get-PropertyValue $script:Info 'ManualActions'
  $notConfigured = Get-PropertyValue $script:Info 'NotConfigured'
  $fallback = [ordered]@{
    Compliant     = $null
    NonCompliant  = $(try { Get-NonCompliantPolicyCount } catch { if (Test-WinEnsExit $_) { throw }; $null })
    NotChecked    = $null
    Exceptions    = $null
    NotApplicable = $null
    ManualActions = @(@($manualActions) | Where-Object { $_ }).Count
    NotConfigured = @(@($notConfigured) | Where-Object { $_ }).Count
  }
  $counts = [ordered]@{}
  foreach ($name in @($fallback.Keys)) {
    $value = Get-PropertyValue $summary $name
    $counts[$name] = if ($null -ne $value) { $value } else { $fallback[$name] }
  }
  $counts['PlannedChanges'] = Get-PropertyValue $script:Info 'PlannedChanges'
  $counts['AppliedChanges'] = Get-PropertyValue $script:Info 'AppliedChanges'
  $counts['Errors'] = Get-ExecutionErrorCount
  return $counts
}

# Writes the end event of the action whose start was written (nothing otherwise) and forgets it. -Result replaces
# the text derived from the exit code (for example, 'Cancelada' or 'Interrumpida')
function Write-WinEnsRunEndEvent {
  param(
    [Parameter(Mandatory = $true)]
    [int]$Code,
    [Parameter()]
    [string]$Result = ''
  )
  $run = $script:EventLogRun
  if ($null -eq $run) { return }
  $script:EventLogRun = $null

  try {
    if (-not $Result) {
      $Result = switch ($Code) {
        0 { 'Completada' }
        2 { 'Completada con elementos pendientes' }
        3 { 'Completada con errores' }
        default { 'Error' }
      }
    }
    $entryType = switch ($Code) { 0 { 'Information' } 2 { 'Warning' } default { 'Error' } }
    $eventId = switch ($Code) { 0 { $script:WinEnsEventIds.Success } 2 { $script:WinEnsEventIds.Pending } default { $script:WinEnsEventIds.Failure } }

    $counts = Get-WinEnsRunCounts
    $labels = [ordered]@{
      Compliant      = 'Cumplen'
      NonCompliant   = 'No cumplen'
      NotChecked     = 'No comprobadas'
      Exceptions     = 'Excepciones'
      NotApplicable  = 'No aplican'
      ManualActions  = 'Acciones manuales'
      NotConfigured  = 'No configuradas'
      PlannedChanges = 'Cambios previstos'
      AppliedChanges = 'Valores restaurados'
      Errors         = 'Errores'
    }
    $countText = @(foreach ($name in @($labels.Keys)) {
        $value = $counts[$name]
        "$($labels[$name]): $(if ($null -ne $value) { $value } else { '-' })"
      }) -join '; '

    $lines = @("WIN-ENS: fin de la acción $(Get-WinEnsEventActionName -Action $run.Action -Simulation $run.WhatIf) con el perfil '$($run.ProfileName)'.")
    $lines += "Resultado: $Result (código de salida $Code)"
    if ($run.BackupName) { $lines += "Copia de seguridad: $($run.BackupName)" }
    $lines += $countText
    $lines += Get-WinEnsEventIdentityLines
    Write-WinEnsEvent -Message ($lines -join "`r`n") -EntryType $entryType -EventId $eventId
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Show-Warning "No se ha podido escribir el evento de fin de la ejecución: $_" -NoConsole
  }
}
