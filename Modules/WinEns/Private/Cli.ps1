###############################################################################
# Cli.ps1
# Interactive menu, selection of profiles and backups, preparation of the data
# folders of an execution, and end of a profile execution with its exit code.
# Used by Invoke-WinEns
###############################################################################

# Adds or replaces a member of the Info object of the execution (it may be a partial object built by the tests)
function Set-InfoProperty {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Name,
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )
  if ($null -eq $script:Info) { return }
  if ($script:Info -is [System.Collections.IDictionary]) { $script:Info[$Name] = $Value; return }
  $script:Info | Add-Member -NotePropertyName $Name -NotePropertyValue $Value -Force
}

# True if the user can answer the questions of the tool: an interactive session whose input is not redirected. A
# scheduled task, a management agent or a pipeline cannot answer them
function Test-InteractiveConsole {
  if (-not [Environment]::UserInteractive) { return $false }
  try {
    return -not [Console]::IsInputRedirected
  }
  catch {
    return $true
  }
}

# Function to count the policies that were evaluated and do not comply. Justified exceptions (without an alternative
# value) and policies that do not apply to this computer are not counted
function Get-NonCompliantPolicyCount {
  $count = 0
  foreach ($groupName in @($script:PolicyMetaStore.Keys)) {
    $groupMeta = $script:GroupMetaStore[$groupName]
    if (-not $groupMeta -or -not (Get-PropertyValue $groupMeta 'ShouldExecute') -or -not (Get-PropertyValue $groupMeta 'Initialized')) { continue }
    foreach ($policyMeta in @($script:PolicyMetaStore[$groupName].Values)) {
      if (-not (Get-PropertyValue $policyMeta 'Initialized') -or (Get-PropertyValue $policyMeta 'IsValid')) { continue }
      $notApplicable = Get-PropertyValue $policyMeta 'NotApplicable'
      if ($null -ne $notApplicable -and "$notApplicable" -ne '' -and $notApplicable -ne $false) { continue }
      $exception = Get-PropertyValue $policyMeta 'Exception'
      if ($null -ne $exception -and -not (Get-PropertyValue $exception 'HasValue')) { continue }
      $count++
    }
  }
  return $count
}

# Function to show the policies that need a manual action
function Show-ManualActions {
  $actions = @($script:Info.ManualActions | Where-Object { $_ })
  if ($actions.Count -eq 0) { return }
  Write-Host ""
  Show-Warning "Acciones manuales pendientes ($($actions.Count)):"
  foreach ($a in $actions) {
    Show-Warning "  - [$($a.Group)] [$($a.Policy)] $($a.Reason)"
  }
}

# Returns the groups and policies that the execution skipped because they are missing from config.json
# (Info.NotConfigured, filled by the profile execution)
function Get-NotConfiguredList {
  $notConfigured = Get-PropertyValue $script:Info 'NotConfigured'
  return @(@($notConfigured) | Where-Object { $_ } | ForEach-Object { "$_" })
}

# Function to show the groups and policies that were skipped because they are missing from config.json
function Show-NotConfigured {
  $items = @(Get-NotConfiguredList)
  if ($items.Count -eq 0) { return }
  Write-Host ""
  Show-Warning "Políticas o grupos que no se han ejecutado porque no están en el archivo de configuración ($($items.Count)). Añádelos desde la opción «Ver configuración» del menú, o escribe cada política con true o false en el archivo de configuración:"
  foreach ($item in $items) {
    Show-Warning "  - $item"
  }
}

# Function to show the final summary of a restore: restored values, policies that already had the value of the
# backup, policies skipped and policies that need a manual action
function Show-RestoreSummary {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName
  )
  $unchanged = 0
  $skipped = 0
  $profileInfo = Get-PropertyValue $script:Info 'Profile'
  $groups = Get-PropertyValue $profileInfo 'Groups'
  foreach ($groupInfo in @($groups)) {
    if ($null -eq $groupInfo) { continue }
    $policies = Get-PropertyValue $groupInfo 'Policies'
    foreach ($policyInfo in @($policies)) {
      switch ("$(Get-PropertyValue $policyInfo 'Status')") {
        'Compliant' { $unchanged++ }
        'Skipped' { $skipped++ }
      }
    }
  }
  $restored = Get-PropertyValue $script:Info 'AppliedChanges'
  if ($null -eq $restored) { $restored = 0 }
  # Get-PropertyValue returns an array as one object: it is assigned first, then enumerated
  $manualActions = Get-PropertyValue $script:Info 'ManualActions'
  $manual = @(@($manualActions) | Where-Object { $_ }).Count
  $errors = Get-ExecutionErrorCount
  Write-Host ""
  Show-Info "[$ProfileName] Resumen de la restauración: $restored valor(es) restaurado(s), $unchanged política(s) ya tenían el valor de la copia, $skipped omitida(s), $manual con acción manual pendiente y $errors error(es)."
}

# Function to show the final result of a profile execution and end it with the matching exit code
function Complete-Execution {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName
  )

  Write-Host ""
  # 'CompletedWithErrors': the profile ran to the end, but some errors were not fatal (StopOnProfileError disabled)
  $profileInfo = Get-PropertyValue $script:Info 'Profile'
  if (-not $profileInfo -or "$(Get-PropertyValue $profileInfo 'Status')" -notin @('Completed', 'CompletedWithErrors')) {
    Exit-WithError "[$ProfileName] El perfil no se ha ejecutado por completo." -Code -2
  }

  $isWhatIf = $script:Info.Action -eq "Set" -and $script:Info.WhatIf
  $actionName = switch ($script:Info.Action) {
    "Set" { if ($isWhatIf) { "Simulación" } else { "Adecuación" } }
    "Restore" { "Restauración" }
    default { "Comprobación" }
  }

  Show-ManualActions
  $manualCount = @($script:Info.ManualActions | Where-Object { $_ }).Count
  # Services disabled by this execution that keep running until the computer restarts (Policy.Service). The value is
  # assigned first: Get-PropertyValue returns an array as one object
  $servicesPendingValue = Get-PropertyValue $script:Info 'ServicesPendingRestart'
  $servicesPending = @(@($servicesPendingValue) | Where-Object { $_ } | ForEach-Object { "$_" })
  if ($servicesPending.Count -gt 0) {
    Write-Host ""
    Show-Warning "Servicios deshabilitados que seguirán en ejecución hasta que se reinicie el equipo ($($servicesPending.Count)): $($servicesPending -join ', ')."
  }
  # A restore does not depend on the configuration: only Test and Set skip what is missing from it
  $notConfiguredCount = 0
  if ($script:Info.Action -ne "Restore") {
    Show-NotConfigured
    $notConfiguredCount = @(Get-NotConfiguredList).Count
  }

  # The CSV file lists every policy of the profile, like the evidence report: also the ones that printed no row (not
  # checked, or justified exceptions)
  if ($script:Info.Action -eq "Test") {
    try {
      Write-UncheckedPolicyCsvRows -ProfileName $ProfileName
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      Show-Warning "No se han podido añadir al archivo CSV las políticas no comprobadas: $_" -NoConsole
    }
  }

  if ($script:Info.Action -eq "Test" -and (Get-PropertyValue $script:Config 'SaveEvidenceReport')) {
    try {
      $evidencePath = Join-Path $script:Paths.LogsFolder "$($script:Info.Timestamp)_$($ProfileName)_evidencias.json"
      $report = New-EvidenceReport -ProfileName $ProfileName -ProfilePath (Join-Path (Join-Path (Get-WinEnsRoot) "Profiles") $ProfileName)
      Save-EvidenceReport -Report $report -Path $evidencePath | Out-Null
      Show-Info "Informe de evidencias guardado en: $evidencePath (hash SHA-256 en $evidencePath.sha256)."
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      Show-Warning "No se ha podido guardar el informe de evidencias: $_"
    }
  }

  if ($script:Info.Action -eq "Restore") {
    Show-RestoreSummary -ProfileName $ProfileName
  }

  # Some settings (user rights, services, security options...) only take effect after a restart. A restore only
  # needs it when some value was actually restored
  $changed = switch ($script:Info.Action) {
    "Set" { -not $isWhatIf -and $script:Info.PlannedChanges -gt 0 }
    "Restore" { $script:Info.AppliedChanges -gt 0 }
    default { $false }
  }
  if ($changed) {
    Write-Host ""
    Show-Warning "Reinicia el equipo para que todos los cambios surtan efecto. Hasta entonces, una comprobación puede mostrar valores que todavía no se aplican."
    try {
      Set-PendingRestartMarker -Path $script:PendingRestartPath -ProfileName $ProfileName -Action $script:Info.Action
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      Show-Warning "No se ha podido guardar el aviso de reinicio pendiente: $_" -NoConsole
    }
  }

  if ((Get-ExecutionErrorCount) -gt 0) {
    Show-Warning "[$ProfileName] $actionName terminada con errores. Revisa el registro de la ejecución."
    Exit-WinEnsRun -Code 3
  }

  switch ($script:Info.Action) {
    "Test" {
      $nonCompliant = Get-NonCompliantPolicyCount
      if ($nonCompliant -gt 0) {
        Show-Warning "[$ProfileName] Comprobación completada: $nonCompliant política(s) no cumplen con el perfil."
        Exit-WinEnsRun -Code 2
      }
      # For example, a version of Windows that no longer receives security updates
      if ($manualCount -gt 0) {
        Show-Warning "[$ProfileName] Comprobación completada: quedan $manualCount acción(es) manual(es) pendiente(s)."
        Exit-WinEnsRun -Code 2
      }
      if ($notConfiguredCount -gt 0) {
        Show-Warning "[$ProfileName] Comprobación completada, pero $notConfiguredCount política(s) o grupo(s) no se han comprobado porque no están en la configuración."
        Exit-WinEnsRun -Code 2
      }
    }
    "Restore" {
      if ($manualCount -gt 0) {
        Show-Warning "[$ProfileName] Restauración completada, pero $manualCount política(s) no se han podido restaurar."
        Exit-WinEnsRun -Code 3
      }
    }
    "Set" {
      if ($isWhatIf -and ($script:Info.PlannedChanges -gt 0 -or $manualCount -gt 0 -or $notConfiguredCount -gt 0)) {
        $manualText = if ($manualCount -gt 0) { " y quedan $manualCount acción(es) manual(es) pendiente(s)" } else { "" }
        $notConfiguredText = if ($notConfiguredCount -gt 0) { " ($notConfiguredCount política(s) o grupo(s) no se han tenido en cuenta porque no están en la configuración)" } else { "" }
        Show-Warning "[$ProfileName] Simulación completada: se ajustarían $($script:Info.PlannedChanges) política(s)$manualText$notConfiguredText. No se ha modificado nada."
        Exit-WinEnsRun -Code 2
      }
      if ($manualCount -gt 0) {
        Show-Warning "[$ProfileName] Adecuación completada, pero quedan $manualCount acción(es) manual(es) pendiente(s)."
        Exit-WinEnsRun -Code 2
      }
      if ($notConfiguredCount -gt 0) {
        Show-Warning "[$ProfileName] Adecuación completada, pero $notConfiguredCount política(s) o grupo(s) no se han aplicado porque no están en la configuración."
        Exit-WinEnsRun -Code 2
      }
    }
  }

  Show-Success "[$ProfileName] $actionName completada."
  Exit-WinEnsRun -Code 0
}

# Function to ask the user for a number between 1 and $Count. Returns the zero-based index, or $null if cancelled
function Read-MenuIndex {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Prompt,
    [Parameter(Mandatory = $true)]
    [int]$Count
  )

  while ($true) {
    $selection = Read-Host -Prompt "$Prompt (1-$Count, Enter para cancelar)"
    if ([string]::IsNullOrWhiteSpace($selection)) {
      return $null
    }
    $number = 0
    if ([int]::TryParse($selection.Trim(), [ref]$number) -and $number -ge 1 -and $number -le $Count) {
      return $number - 1
    }
    Write-Host "Selección no válida. Introduce un número entre 1 y $Count." -ForegroundColor Yellow
  }
}

# Function to ask for confirmation before modifying the system. Non-interactive executions (-Action) do not ask
function Confirm-Execution {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Message
  )

  if ($script:Cli.Action) {
    return $true
  }
  Write-Host ""
  Write-Host $Message -ForegroundColor Yellow
  $answer = Read-Host -Prompt "¿Continuar? (S/N)"
  return ($answer -match '^\s*[sSyY]')
}

# Function to show the action menu and read the selected option
function Show-ActionMenu {
  Write-Host ""
  Write-Host "Acciones disponibles:" -ForegroundColor Yellow
  Write-Host "1) Comprobar el estado" -ForegroundColor DarkCyan
  Write-Host "2) Simular la aplicación de un perfil (no modifica nada)" -ForegroundColor DarkCyan
  Write-Host "3) Aplicar un perfil" -ForegroundColor DarkCyan
  Write-Host "4) Restaurar copia" -ForegroundColor DarkCyan
  Write-Host "5) Ver configuración" -ForegroundColor DarkCyan
  Write-Host "6) Recargar configuración" -ForegroundColor DarkCyan
  Write-Host "7) Salir" -ForegroundColor DarkCyan
  Write-Host ""
  return Read-Host -Prompt "Introduce la opción"
}

# Text shown next to a profile in the menu: the category and information of the guide it follows (its Baseline). A
# profile of a previous guide (Legacy in its manifest) ends with ' (heredado, <guide>)'. Empty if the profile has no
# Baseline or it cannot be read
function Get-ProfileMenuLabel {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName
  )
  if (-not (Get-Command -Name Get-ProfileBaseline -ErrorAction SilentlyContinue)) { return '' }
  try {
    $baseline = Get-ProfileBaseline -ProfileName $ProfileName
    $isLegacy = [bool](Test-ProfileLegacy -ProfileName $ProfileName)
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Show-Warning "No se ha podido leer la guía de referencia del perfil '$ProfileName': $_" -NoConsole
    return ''
  }
  if ($null -eq $baseline -and -not $isLegacy) { return '' }
  $parts = @()
  $category = Get-PropertyValue $baseline 'Category'
  $information = Get-PropertyValue $baseline 'Information'
  $guide = Get-PropertyValue $baseline 'Guide'
  $edition = Get-PropertyValue $baseline 'Edition'
  if ($category) { $parts += "categoría $category" }
  if ($information) { $parts += "información $information" }
  # The guide of a legacy profile is named in its own mark
  if ($guide -and -not $isLegacy) { $parts += "$guide" }
  if ($edition) { $parts += "$edition" }
  $label = if ($parts.Count -gt 0) { " ($($parts -join ', '))" } else { '' }
  if ($isLegacy) {
    $label += $(if ($guide) { " (heredado, $guide)" } else { ' (heredado)' })
  }
  return $label
}

# Profile folders in the order of the menu: the profiles of the current guides first and the legacy ones (Legacy in
# their manifest) after them, each part by name
function Get-ProfileMenuOrder {
  param(
    [Parameter()]
    [object[]]$Folders = @()
  )
  $entries = @(foreach ($folder in @($Folders)) {
      if ($null -eq $folder) { continue }
      $isLegacy = $false
      try { $isLegacy = [bool](Test-ProfileLegacy -ProfileName "$($folder.Name)") }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Write-Verbose "No se ha podido leer el manifest del perfil '$($folder.Name)': $_"
      }
      [PSCustomObject]@{ Folder = $folder; Legacy = $isLegacy; Name = "$($folder.Name)" }
    })
  # Ordinal comparison of the names: the same order on every culture
  $current = [string[]]@($entries | Where-Object { -not $_.Legacy } | ForEach-Object { $_.Name })
  $legacy = [string[]]@($entries | Where-Object { $_.Legacy } | ForEach-Object { $_.Name })
  [System.Array]::Sort($current, [System.StringComparer]::OrdinalIgnoreCase)
  [System.Array]::Sort($legacy, [System.StringComparer]::OrdinalIgnoreCase)
  $ordered = @(foreach ($name in @($current) + @($legacy)) {
      $entries | Where-Object { $_.Name -ceq $name } | Select-Object -First 1 | ForEach-Object { $_.Folder }
    })
  return , $ordered
}

# Shows the notice of a profile (Notice in its manifest) and, for a profile of a previous guide, that it is a legacy
# profile. Called when the profile has been selected, before it runs
function Show-ProfileSelectionNotice {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName
  )
  $header = $null
  try { $header = Get-ProfileManifestHeader -ProfileName $ProfileName }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Write-Verbose "No se ha podido leer el manifest del perfil '$ProfileName': $_"
  }
  if ($null -eq $header) { return }
  if ($header.Legacy) {
    $guide = Get-PropertyValue $header.Baseline 'Guide'
    $guideText = if ($guide) { " de la guía $guide" } else { '' }
    Show-Warning "[$ProfileName] Es un perfil heredado$guideText. Se mantiene para las organizaciones que todavía lo usan; para un sistema nuevo, elige un perfil de la guía vigente."
  }
  if ($header.Notice) {
    Show-Warning "[$ProfileName] $($header.Notice)"
  }
}

# Records in the Info object (PendingRestart) a restart pending since a previous application or restore: a marker of
# Get-PendingRestartMarker, or $null. The date is saved as ISO 8601 text. For the profile execution (Invoke-Profile)
function Set-InfoPendingRestart {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Marker
  )
  $value = $null
  if ($null -ne $Marker) {
    $time = Get-PropertyValue $Marker 'TimeUtc'
    $value = [ordered]@{
      # Dates are saved as ISO 8601 text: Windows PowerShell would write them as '\/Date(...)\/'
      TimeUtc     = $(if ($time -is [DateTime]) { $time.ToUniversalTime().ToString('o') } else { "$time" })
      ProfileName = "$(Get-PropertyValue $Marker 'ProfileName')"
      Action      = "$(Get-PropertyValue $Marker 'Action')"
    }
  }
  Set-InfoProperty -Name PendingRestart -Value $value
}

# Creates the CSV file of results of a Test, writes its header and the row of the support of Windows
function Initialize-ResultsCsv {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path
  )
  $script:ResultsFile = [System.IO.File]::Open($Path, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::Read)
  $script:ResultsWriter = [System.IO.StreamWriter]::new($script:ResultsFile, [System.Text.Encoding]::UTF8)
  $script:ResultsWriter.AutoFlush = $true
  # The header and the rows use the columns and the delimiter of the reports (PrintsAndLogs.ps1)
  $header = if (Get-Command -Name Get-ResultsCsvHeader -ErrorAction SilentlyContinue) { Get-ResultsCsvHeader } else { "Grupo,Política,Medida ENS,Descripción,Esperado,Actual,Correcto" }
  $script:ResultsWriter.WriteLine($header)
  Write-SystemSupportCsvRow
}

# Writes to the CSV file of results an informational row with the support of Windows (ENS op.exp.4), checked by
# Invoke-SystemChecks before the profile
function Write-SystemSupportCsvRow {
  if (-not $script:ResultsWriter) { return }
  $support = Get-PropertyValue (Get-PropertyValue $script:Info 'System') 'Support'
  $status = "$(Get-PropertyValue $support 'Status')"
  $isValid = $status -in @('Supported', 'Ending', 'Esu')
  $label = if ($isValid) { 'Correcto' } elseif ($status -eq 'Unsupported') { 'No conforme' } else { 'No comprobada' }
  $current = Get-WindowsSupportText -Support $support
  $description = 'Versión de Windows que recibe actualizaciones de seguridad'
  if (Get-Command -Name Write-ResultsCsvRow -ErrorAction SilentlyContinue) {
    Write-ResultsCsvRow -GroupName 'Sistema' -PolicyName 'Windows_Support' -EnsMeasure 'op.exp.4' -Description $description `
      -ExpectedText 'Con soporte' -CurrentText $current -IsValid $isValid -Status $label -Enabled $true -Reason (Get-PropertyValue $support 'Message')
  }
  else {
    $fields = @($description, 'Con soporte', $current) | ForEach-Object { '"' + ("$_" -replace '"', '""') + '"' }
    $script:ResultsWriter.WriteLine("Sistema,Windows_Support,op.exp.4,$($fields -join ','),$(if ($isValid) { 'true' } else { 'false' })")
  }
}

# Function to select a profile by listing folders under Profiles\, then execute it
function Select-ExecuteProfile {
  $profilesPath = Join-Path (Get-WinEnsRoot) "Profiles"
  # Profiles of the current guides first, then the legacy ones. Assigned before @(): the function returns one list
  $profileOrder = Get-ProfileMenuOrder -Folders @(Get-ChildItem $profilesPath -Directory)
  $profileFolders = @($profileOrder)

  if ($profileFolders.Count -eq 0) {
    Exit-WithError "No hay perfiles disponibles en: $profilesPath"
    # Non-fatal error (StopOnProfileError disabled while a profile is running): there is nothing to execute
    return
  }

  # If profile is already set, skip selection
  if ($script:Cli.ProfileName) {
    $selectedProfile = $profileFolders | Where-Object { $_.Name -eq $script:Cli.ProfileName } | Select-Object -First 1
    if (-not $selectedProfile) {
      Exit-WithError "Perfil no encontrado: $($script:Cli.ProfileName)"
      # Non-fatal error (StopOnProfileError disabled while a profile is running): there is nothing to execute
      return
    }
    $profileName = $selectedProfile.Name
  }
  elseif ($script:Cli.Action) {
    # A non-interactive execution cannot show the menu: it would wait for an answer forever
    Exit-WithError "Falta el parámetro -ProfileName, obligatorio en una ejecución no interactiva (-Action $($script:Cli.Action))."
    return
  }
  else {
    Write-Host "`nPerfiles disponibles:"
    Write-Host "El perfil se elige para todo el sistema de información, según su categoría y la clasificación de su información, y se aplica el mismo en todos sus equipos." -ForegroundColor DarkGray
    Write-Host ""
    for ($i = 0; $i -lt $profileFolders.Count; $i++) {
      $label = Get-ProfileMenuLabel -ProfileName $profileFolders[$i].Name
      Write-Host ("{0}) {1}{2}" -f ($i + 1), $profileFolders[$i].Name, $label) -ForegroundColor DarkCyan
    }
    Write-Host ""
    $selIndex = Read-MenuIndex -Prompt "Selecciona el perfil" -Count $profileFolders.Count
    if ($null -eq $selIndex) {
      return
    }

    $selectedProfile = $profileFolders[$selIndex]
    $profileName = $selectedProfile.Name
  }

  # What the operator must know about the selected profile (its notice, or that it is a legacy profile)
  Show-ProfileSelectionNotice -ProfileName $profileName

  # A restart pending since the last application or restore is announced before a Test (Invoke-Profile records it
  # in the run information)
  $pendingRestart = if ($script:PendingRestartPath) { Get-PendingRestartMarker -Path $script:PendingRestartPath } else { $null }
  if ($script:Info.Action -eq "Test" -and $pendingRestart) {
    Show-Warning "El equipo no se ha reiniciado desde la última vez que se aplicó o restauró un perfil ($($pendingRestart.ProfileName), $($pendingRestart.TimeUtc.ToLocalTime().ToString('g'))). Algunos resultados pueden no reflejar todavía esos cambios."
  }

  # The version of Windows and the management of the computer are checked before testing or applying a profile (and
  # before the CSV file is created, so that it can include the support of Windows)
  $script:Info.System = Invoke-SystemChecks

  if ($script:Info.Action -eq "Test" -and (Get-PropertyValue $script:Config 'SaveResultsAsCSV')) {
    $resultsFilePath = Join-Path $script:Paths.LogsFolder "$($script:Info.Timestamp)_$profileName.csv"
    try {
      Initialize-ResultsCsv -Path $resultsFilePath
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      Exit-WithError -Message "No se ha podido crear el archivo de resultados: $resultsFilePath. $_"
    }
  }
  elseif ($script:Info.Action -eq "Set") {
    # The folder is created only when there is something to back up. A simulation does not create anything
    $script:BackupFolderPath = if ($script:Info.WhatIf) { $null } else { Join-Path $script:Paths.BackupsFolder "$($script:Info.Timestamp)`_$profileName" }
  }

  Write-WinEnsRunStartEvent -ProfileName $profileName
  Invoke-Profile -ProfileName $profileName

  if ($script:Info.Profile -and $script:Info.Profile.Status -eq 'Cancelled') {
    Clear-CancelledExecution
    return
  }

  Complete-Execution -ProfileName $profileName
}

# Function to forget a cancelled profile execution, so that the next action of the menu starts clean. The start event
# written for it gets its end event
function Clear-CancelledExecution {
  Write-Host "Operación cancelada."
  Write-WinEnsRunEndEvent -Code 1 -Result 'Cancelada por el usuario'
  $script:Info.Profile = $null
  $script:Info.Error = @()
  Save-GlobalInfo
}

# Returns the reasons why the origin and content of a backup cannot be trusted without a confirmation (Problems: a
# backup without metadata, incomplete or that does not record its computer) and the warnings about it (Warnings). A
# backup created on a computer with another name (maybe a clone with the same MachineGuid) is already a warning of
# Test-BackupIntegrity, shown before these
function Get-BackupTrustProblems {
  param(
    [Parameter(Mandatory = $true)]
    [object]$Backup
  )
  $problems = New-Object System.Collections.Generic.List[string]
  $warnings = New-Object System.Collections.Generic.List[string]

  $metadata = $null
  if (Get-PropertyValue $Backup 'HasMetadata') {
    try {
      $metadata = Read-BackupMetadata -FolderPath "$(Get-PropertyValue $Backup 'FullName')"
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      # The integrity check already reports invalid metadata as an error
      Write-Verbose "Metadatos no válidos: $_"
    }
  }

  if ($null -eq $metadata) {
    if (-not (Get-PropertyValue $Backup 'MetadataError')) {
      $problems.Add('La copia no tiene metadatos (formato anterior): no se puede comprobar su integridad ni en qué equipo se creó.')
    }
  }
  else {
    if (-not (Get-PropertyValue $metadata 'Complete')) {
      $problems.Add('La copia no llegó a completarse (la ejecución que la creó se interrumpió), por lo que no se ha podido comprobar la integridad de su contenido.')
    }
    if (-not (Get-PropertyValue $metadata 'MachineId')) {
      $problems.Add('Los metadatos de la copia no indican en qué equipo se creó.')
    }
  }

  return [PSCustomObject]@{
    Problems = @($problems)
    Warnings = @($warnings)
  }
}

# Scope of a Windows component recorded in a backup (WindowsComponent), as the restore summary shows it
$script:RestoreComponentScopeTexts = @{
  Provisioned = 'aprovisionado'
  Installed   = 'instalado'
  Capability  = 'capacidad'
  Feature     = 'característica'
}

# Text of a value in the list of changes of a restore. Backup entries of format 3 ({ WinEnsBackupEntry; Value; Exists;
# ... }) show their value, or that the setting did not exist. Per-user registry entries ({ WinEnsBackupEntry;
# Format = 'PerUser'; Profiles }) show the value of each user profile. The entries of an audit subcategory (with
# SubcategoryGuid) show the Spanish text of the setting, and the Windows components of a backup ({ Scope; Name;
# FullName }) their names and scope. -PolicyMeta (optional) is the policy the value belongs to: its comparison method
# gives the text of the current value (an audit setting, a list of components)
function Format-RestoreValue {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value,
    [Parameter()]
    [AllowNull()]
    [object]$PolicyMeta = $null
  )
  if ($null -ne $Value -and (Test-HasProperty $Value 'WinEnsBackupEntry') -and "$(Get-PropertyValue $Value 'Format')" -eq 'PerUser') {
    $profiles = Get-PropertyValue $Value 'Profiles'
    $pairs = @(
      if ($profiles -is [System.Collections.IDictionary]) { $profiles.Keys | ForEach-Object { [PSCustomObject]@{ Name = "$_"; Entry = $profiles[$_] } } }
      elseif ($null -ne $profiles) { $profiles.PSObject.Properties | ForEach-Object { [PSCustomObject]@{ Name = $_.Name; Entry = $_.Value } } }
    )
    if ($pairs.Count -eq 0) { return 'N/A' }
    $parts = foreach ($pair in $pairs) {
      $profileText = if ((Get-PropertyValue $pair.Entry 'Exists') -eq $false) { '(no definido)' } else { Format-RestoreValue -Value (Get-PropertyValue $pair.Entry 'Value') }
      "$($pair.Name): $profileText"
    }
    $text = @($parts) -join '; '
    if ($text.Length -gt 200) { $text = $text.Substring(0, 197) + '...' }
    return $text
  }
  $policyType = "$(Get-PropertyValue $PolicyMeta 'Type')"
  if ($null -ne $Value -and (Test-HasProperty $Value 'WinEnsBackupEntry')) {
    $exists = Get-PropertyValue $Value 'Exists'
    $isAudit = Test-HasProperty $Value 'SubcategoryGuid'
    if ($exists -eq $false) {
      # Nothing of a Windows component was installed
      if ($policyType -eq 'WindowsComponent') { return '(ninguno)' }
      return '(no definido)'
    }
    $Value = Get-PropertyValue $Value 'Value'
    if ($isAudit) {
      $auditText = Get-PolicySchemaAuditText $Value
      if ($null -ne $auditText) { return $auditText }
    }
  }
  elseif ($null -ne $PolicyMeta) {
    # A current value: the text the reports show for the method of the policy
    $Value = ConvertTo-PolicySchemaDisplayValue -PolicyMeta $PolicyMeta -Value $Value -Role Current -AsText
  }
  if ($null -eq $Value) { return 'N/A' }
  # After the JSON round trip a list of one component is a single object
  $isObjectValue = $Value -is [System.Collections.IDictionary] -or $Value -is [System.Management.Automation.PSCustomObject]
  if ($isObjectValue -and (Test-HasProperty $Value 'Scope') -and (Test-HasProperty $Value 'Name')) { $Value = [object[]]@($Value) }
  # Windows components of a backup: '<name> (<scope>)'. The list is enumerated with foreach: @() around a parameter
  # that holds a generic list can throw
  $isList = $Value -is [System.Collections.IEnumerable] -and $Value -isnot [string] -and $Value -isnot [System.Collections.IDictionary]
  $isComponentList = $false
  $itemCount = 0
  if ($isList) {
    foreach ($item in $Value) {
      $itemCount++
      if ($null -ne $item -and (Test-HasProperty $item 'Scope') -and (Test-HasProperty $item 'Name')) { $isComponentList = $true }
    }
  }
  if ($isComponentList) {
    $components = @(foreach ($item in $Value) {
        if ($null -eq $item) { continue }
        $scope = "$(Get-PropertyValue $item 'Scope')"
        $scopeText = if ($script:RestoreComponentScopeTexts.ContainsKey($scope)) { $script:RestoreComponentScopeTexts[$scope] } else { $scope }
        $itemName = "$(Get-PropertyValue $item 'Name')"
        if ($scopeText) { "$itemName ($scopeText)" } else { $itemName }
      })
    $text = $components -join ', '
    if ($text.Length -gt 200) { $text = $text.Substring(0, 197) + '...' }
    return $text
  }
  if ($policyType -eq 'WindowsComponent' -and $isList -and $itemCount -eq 0) { return '(ninguno)' }
  if ($Value -is [string]) {
    $text = if ([string]::IsNullOrWhiteSpace($Value)) { '(vacío)' } else { $Value }
  }
  elseif ($Value -is [System.Collections.IDictionary] -or $Value -is [System.Management.Automation.PSCustomObject]) {
    $text = $Value | ConvertTo-Json -Compress -Depth 5
  }
  elseif ($Value -is [System.Collections.IEnumerable]) {
    $items = @($Value | ForEach-Object { if ($null -eq $_) { 'N/A' } elseif ($_ -is [string] -or $_ -is [ValueType]) { "$_" } else { $_ | ConvertTo-Json -Compress -Depth 5 } })
    $text = if ($items.Count -eq 0) { '(vacío)' } else { $items -join ', ' }
  }
  else {
    $text = "$Value"
  }
  if ($text.Length -gt 200) { $text = $text.Substring(0, 197) + '...' }
  return $text
}

# Shows, policy by policy, the current value and the value of the backup that is going to be restored. It reads the
# plan of a restore (GroupMeta.Planned after the RestorePending action), the current values (PolicyMeta.CurrentValue)
# and the backup (GroupMeta.Backup). Returns the number of policies listed
function Show-RestoreChanges {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter()]
    [object[]]$Groups = @()
  )
  Show-Header3Lines "CAMBIOS PREVISTOS EN LA RESTAURACIÓN"
  $count = 0
  foreach ($g in @($Groups)) {
    if ($null -eq $g) { continue }
    $groupName = "$(Get-PropertyValue $g 'Name')"
    $groupMeta = $script:GroupMetaStore[$groupName]
    $planned = Get-PropertyValue $groupMeta 'Planned'
    if ($null -eq $planned) { continue }
    $backup = Get-PropertyValue $groupMeta 'Backup'
    $policies = $script:PolicyMetaStore[$groupName]
    foreach ($name in @($planned.Keys)) {
      $policyMeta = if ($policies) { $policies[$name] } else { $null }
      $current = Format-RestoreValue -Value (Get-PropertyValue $policyMeta 'CurrentValue') -PolicyMeta $policyMeta
      $backupValue = Format-RestoreValue -Value (Get-PropertyValue $backup "$name") -PolicyMeta $policyMeta
      Show-Info "[$groupName] [$name] valor actual: $current -> valor de la copia: $backupValue"
      $count++
    }
  }
  if ($count -eq 0) {
    Show-Info "[$ProfileName] No hay valores que restaurar."
  }
  else {
    Write-Host ""
    Show-Info "[$ProfileName] Se restaurarán $count política(s) al valor de la copia."
  }
  return $count
}

# Function to restore a backup
function Restore-Backup {
  $backups = @(Get-BackupList -BackupsFolder $script:Paths.BackupsFolder)
  if ($backups.Count -eq 0) {
    Exit-WithError "No hay copias de seguridad disponibles para este equipo."
    # Non-fatal error (StopOnProfileError disabled while a profile is running): there is nothing to restore
    return
  }

  # If backup is already set, skip selection
  if ($script:Cli.Action -eq "RestoreLast") {
    # The newest copy taken when applying a profile: copies taken before a restore are skipped, so that
    # the last application is undone instead of restoring an already adjusted state
    $selectedBackup = Get-LatestApplyBackup -BackupsFolder $script:Paths.BackupsFolder
    if (-not $selectedBackup) {
      Exit-WithError "No hay ninguna copia de una aplicación de perfil con políticas que restaurar."
      return
    }
  }
  elseif ($script:Cli.BackupName) {
    $selectedBackup = $backups | Where-Object { $_.Name -eq $script:Cli.BackupName } | Select-Object -First 1
    if (-not $selectedBackup) {
      Exit-WithError "Copia de seguridad no encontrada: $($script:Cli.BackupName)"
      return
    }
  }
  elseif ($script:Cli.Action) {
    # A non-interactive execution cannot show the menu: it would wait for an answer forever
    Exit-WithError "Falta el parámetro -BackupName, obligatorio con -Action Restore en una ejecución no interactiva (o usa -Action RestoreLast para deshacer la última aplicación de un perfil)."
    return
  }
  else {
    Write-Host "`nCopias disponibles para este equipo:"
    Write-Host ""
    for ($i = 0; $i -lt $backups.Count; $i++) {
      $b = $backups[$i]
      $labels = @("$($b.PolicyCount) política(s)")
      if ($b.Kind -eq 'PreRestore') { $labels += "estado anterior a una restauración" }
      if ($b.Complete -eq $false) { $labels += "incompleta" }
      if ($b.MetadataError) { $labels += "metadatos no válidos" }
      elseif (-not $b.HasMetadata) { $labels += "formato anterior" }
      Write-Host ("{0}) {1} ({2})" -f ($i + 1), $b.Name, ($labels -join ', ')) -ForegroundColor DarkCyan
    }
    Write-Host ""
    $selIndex = Read-MenuIndex -Prompt "Selecciona la copia a restaurar" -Count $backups.Count
    if ($null -eq $selIndex) {
      return
    }

    $selectedBackup = $backups[$selIndex]
  }

  $profileName = $selectedBackup.ProfileName
  if (-not $profileName) {
    Exit-WithError "No se ha podido determinar el perfil de la copia de seguridad '$($selectedBackup.Name)'."
    return
  }

  $interactive = [bool](Get-PropertyValue $script:Info 'Interactive')

  # Integrity check. A copy with errors is only restored if the user confirms it in an interactive execution
  $integrity = Test-BackupIntegrity -FolderPath $selectedBackup.FullName
  foreach ($warning in @($integrity.Warnings)) {
    Show-Warning "[$($selectedBackup.Name)] $warning"
  }
  if (@($integrity.Errors).Count -gt 0) {
    foreach ($problem in @($integrity.Errors)) {
      Show-Error "[$($selectedBackup.Name)] $problem"
    }
    if (-not $interactive) {
      Exit-WithError "La copia de seguridad '$($selectedBackup.Name)' no ha superado la comprobación de integridad, por lo que no se restaurará."
      return
    }
    if (-not (Confirm-Execution "La copia de seguridad no ha superado la comprobación de integridad. Restaurarla puede aplicar valores que no proceden de este equipo o que han sido modificados.")) {
      Write-Host "Operación cancelada."
      return
    }
  }

  # Origin of the copy. A copy whose integrity and origin cannot be checked is only restored if the user confirms it
  $trust = Get-BackupTrustProblems -Backup $selectedBackup
  foreach ($warning in @($trust.Warnings)) {
    Show-Warning "[$($selectedBackup.Name)] $warning"
  }
  if (@($trust.Problems).Count -gt 0) {
    foreach ($problem in @($trust.Problems)) {
      Show-Warning "[$($selectedBackup.Name)] $problem"
    }
    if (-not $interactive) {
      Exit-WithError "La copia de seguridad '$($selectedBackup.Name)' no se restaurará en una ejecución no interactiva, porque no se puede comprobar su integridad o su origen. Restáurala desde el menú de la herramienta para confirmarlo."
      return
    }
    if (-not (Confirm-Execution "No se puede comprobar la integridad o el origen de esta copia. Restáurala solo si sabes que se creó en este equipo y que nadie la ha modificado.")) {
      Write-Host "Operación cancelada."
      return
    }
  }

  if (-not (Confirm-Execution "Se va a restaurar en este equipo la copia '$($selectedBackup.Name)' (perfil '$profileName', $($selectedBackup.PolicyCount) política(s)). Antes se guardará una copia del estado actual.")) {
    Write-Host "Operación cancelada."
    return
  }

  $script:BackupFolderPath = $selectedBackup.FullName
  $script:PreRestoreFolderPath = Join-Path $script:Paths.BackupsFolder "$($script:Info.Timestamp)`_$profileName"
  Show-Info -Message "Restaurando copia de seguridad: $($script:BackupFolderPath)" -NoConsole

  Write-WinEnsRunStartEvent -ProfileName $profileName -BackupName $selectedBackup.Name
  Invoke-Profile -ProfileName $profileName

  if ($script:Info.Profile -and $script:Info.Profile.Status -eq 'Cancelled') {
    Clear-CancelledExecution
    return
  }

  Complete-Execution -ProfileName $profileName
}

###############################################################################
# Preparation of an execution (used by Invoke-WinEns)
###############################################################################

# Creates a data folder of the tool (Logs, Backups or Temp) if it does not exist, and gives it protected permissions
# (SYSTEM, Administrators and the account that runs the tool) when they have drifted, for example after
# Repair-InstallLocationPermissions or when the folder was created by version 2.0.0. Throws only if the folder cannot
# be created; a failure to protect it is a warning
function Initialize-WinEnsDataFolder {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path
  )
  if (-not (Test-Path -LiteralPath $Path)) {
    New-Item -Path $Path -ItemType Directory -ErrorAction Stop | Out-Null
  }
  try {
    $item = Get-Item -LiteralPath $Path -Force
    if (-not (Test-DataFolderAcl -Acl (Get-ObjectSecurity -Item $item))) {
      Set-DataFolderAcl -Path $Path
      Show-Info -Message "Permisos restringidos a SYSTEM, Administradores y la cuenta actual en la carpeta '$Path'." -NoConsole
    }
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Show-Warning "No se han podido restringir los permisos de la carpeta '$Path': otros usuarios del equipo podrían leer su contenido. $_"
  }
}

# Returns a timestamp for the files of a new execution whose log and run JSON do not exist yet. The mutex prevents two
# executions at the same time, but two consecutive ones can start within the same second
function New-WinEnsRunTimestamp {
  param(
    [Parameter(Mandatory = $true)]
    [string]$LogsFolder
  )
  $timestamp = (Get-Date).ToString("yyyy-MM-dd_HH-mm-ss")
  for ($i = 0; $i -lt 20; $i++) {
    if (-not (Test-Path -LiteralPath (Join-Path $LogsFolder "$timestamp.log")) -and -not (Test-Path -LiteralPath (Join-Path $LogsFolder "$timestamp.json"))) {
      return $timestamp
    }
    Start-Sleep -Milliseconds 250
    $timestamp = (Get-Date).ToString("yyyy-MM-dd_HH-mm-ss")
  }
  return $timestamp
}

# Removes the temporary folders left by previous executions that ended abruptly. It is only called while this
# execution holds the mutex, so no other execution is using them. Reparse points are never followed
function Clear-StaleTempFolders {
  param(
    [Parameter(Mandatory = $true)]
    [string]$TempRoot,
    [Parameter(Mandatory = $true)]
    [string]$Keep
  )
  if (-not (Test-Path -LiteralPath $TempRoot -PathType Container)) { return }
  foreach ($item in Get-ChildItem -LiteralPath $TempRoot -Directory -Force -ErrorAction Stop) {
    if ($item.FullName -eq $Keep) { continue }
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
    if ($item.Name -notmatch '\A\d{4}-\d{2}-\d{2}_\d{2}-\d{2}-\d{2}_\d+\z') { continue }
    Remove-Item -LiteralPath $item.FullName -Recurse -Force -ErrorAction Stop
    Show-Info -Message "Carpeta temporal de una ejecución anterior eliminada: $($item.Name)" -NoConsole
  }
}

# Days that the files of the Logs folder are kept (config key LogRetentionDays). 0 (the default) keeps them forever
function Get-LogRetentionDays {
  $value = Get-PropertyValue $script:Config 'LogRetentionDays'
  $days = 0
  if ($null -ne $value -and [int]::TryParse("$value", [ref]$days) -and $days -gt 0) { return $days }
  return 0
}

# Removes the files of the logs folder of this computer older than the retention period: logs, run JSON, results and
# evidence reports. The files of this execution (KeepPrefix, its timestamp) and the pending restart marker are kept,
# and the backups are never removed. Returns the number of files removed
function Remove-ExpiredLogFiles {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Folder,
    [Parameter(Mandatory = $true)]
    [int]$Days,
    [Parameter()]
    [string]$KeepPrefix = ''
  )
  if ($Days -le 0 -or -not (Test-Path -LiteralPath $Folder -PathType Container)) { return 0 }
  $limit = (Get-Date).AddDays(-$Days)
  $removed = 0
  foreach ($file in Get-ChildItem -LiteralPath $Folder -File -Force -ErrorAction Stop) {
    if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
    if ($file.Name -eq 'pending-restart.json') { continue }
    if ($KeepPrefix -and $file.Name.StartsWith($KeepPrefix, [StringComparison]::OrdinalIgnoreCase)) { continue }
    if ($file.LastWriteTime -ge $limit) { continue }
    try {
      Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop
      $removed++
      Show-Info -Message "Archivo de registro eliminado por antigüedad (LogRetentionDays = $Days): $($file.Name)" -NoConsole
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      Show-Warning "No se ha podido eliminar el archivo de registro '$($file.Name)': $_" -NoConsole
    }
  }
  if ($removed -gt 0) {
    Show-Info "Se han eliminado $removed archivo(s) de registro con más de $Days día(s) de antigüedad (LogRetentionDays)."
  }
  return $removed
}
