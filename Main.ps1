###############################################################################
# Main.ps1
# Main entry point for the script
###############################################################################

# Non-interactive CLI
param(
    [ValidateSet('Test', 'Set', 'Restore', 'RestoreLast')]
    [string]$Action,
    [Parameter()]
    [string]$ProfileName,
    [Parameter()]
    [string]$BackupName,
    [Parameter()]
    [string]$ConfigFile = "config.json",
    [Parameter()]
    [switch]$Quiet,
    [Parameter()]
    [switch]$RepairPermissions,
    [Parameter()]
    [switch]$WhatIf,
    [Parameter()]
    [switch]$Force
)

#Requires -Version 5.1

# Exit codes:
#   0 = execution completed (and, in Test, every policy complies)
#   1 = error or cancelled
#   2 = completed, but something is still pending: policies that do not comply (Test), changes that would be
#       applied (-WhatIf) or manual actions that the tool did not perform (Set)
#   3 = the action (Test, -WhatIf, Set or Restore) completed with errors (only when StopOnProfileError is disabled),
#       or Restore completed but some policies could not be restored

# -WhatIf simulates the application of a profile
if ($WhatIf) {
    if (-not $Action) {
        $Action = 'Set'
    }
    elseif ($Action -ne 'Set') {
        Write-Host "-WhatIf solo se puede usar para simular la aplicación de un perfil (-Action Set)." -ForegroundColor Red
        exit 1
    }
}

[Console]::OutputEncoding = [Text.Encoding]::UTF8
[Console]::InputEncoding = [Text.Encoding]::UTF8

# Privilege check
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (!$currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "Se requieren privilegios de administrador. Elevando..."
    $arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""

    # Pass through all received parameters
    if ($Action) { $arguments += " -Action `"$Action`"" }
    if ($ProfileName) { $arguments += " -ProfileName `"$ProfileName`"" }
    if ($BackupName) { $arguments += " -BackupName `"$BackupName`"" }
    if ($ConfigFile -and $ConfigFile -ne "config.json") { $arguments += " -ConfigFile `"$ConfigFile`"" }
    if ($Quiet) { $arguments += " -Quiet" }
    if ($RepairPermissions) { $arguments += " -RepairPermissions" }
    if ($WhatIf) { $arguments += " -WhatIf" }
    if ($Force) { $arguments += " -Force" }

    # Wait for the elevated process so that its exit code can be returned to the caller
    try {
        $elevated = Start-Process PowerShell.exe -Verb RunAs -ArgumentList $arguments -Wait -PassThru -ErrorAction Stop
        exit $elevated.ExitCode
    }
    catch {
        Write-Host "No se ha podido elevar la ejecución: $_" -ForegroundColor Red
        exit 1
    }
}

# Set window size
# $windowWidth = 80
# $windowHeight = 40
# $bufferWidth = [Math]::Max($windowWidth, 120) # Must be at least 120 and >= $windowWidth
# $bufferHeight = 1000 # Scrollable lines
# $host.UI.RawUI.BufferSize = New-Object Management.Automation.Host.Size($bufferWidth, $bufferHeight)
# $host.UI.RawUI.WindowSize = New-Object Management.Automation.Host.Size($windowWidth, $windowHeight)

# Customize window
$Host.UI.RawUI.BackgroundColor = "Black"
$Host.UI.RawUI.ForegroundColor = "White"
$Host.UI.RawUI.WindowTitle = "Script para la adecuación al ENS - PowerShell"
Clear-Host

# Check that non-administrators cannot modify the tool before loading any of its code or data
. "$PSScriptRoot\Modules\InstallSecurity.ps1"
if (-not (Assert-InstallLocationSecurity -Root $PSScriptRoot -Repair:$RepairPermissions -NonInteractive:([bool]$Action))) {
    if (-not $Quiet) {
        Write-Host "`nPresiona Enter para salir..."
        Read-Host | Out-Null
    }
    exit 1
}

# Import the version of the tool
Import-Module "$PSScriptRoot\Modules\Version.ps1"
# Import utility functions
Import-Module "$PSScriptRoot\Modules\Utils.ps1"
# Import PrintsAndLogs, where print functions are defined
Import-Module "$PSScriptRoot\Modules\PrintsAndLogs.ps1"
# Import the shared policy catalog
Import-Module "$PSScriptRoot\Modules\Catalog.ps1"
# Import configuration functions
Import-Module "$PSScriptRoot\Modules\Config.ps1"
# Import profile executor
Import-Module "$PSScriptRoot\Modules\ProfileExecutor.ps1"
# Import templates
Import-Module "$PSScriptRoot\Modules\Templates.ps1"
# Import the checks of the version of Windows and the management of the computer
Import-Module "$PSScriptRoot\Modules\SystemInfo.ps1"
# Import the evidence report of a profile check
Import-Module "$PSScriptRoot\Modules\Evidence.ps1"

# Global object with general execution information
$Global:Info = [PSCustomObject]@{
    Timestamp = (Get-Date).ToString("yyyy-MM-dd_HH-mm-ss")
    ToolVersion = Get-WinEnsVersion
    MachineId = Get-ItemPropertyValue -Path "HKLM:\SOFTWARE\Microsoft\Cryptography" -Name "MachineGuid"
    Action         = ''
    Error          = ''
    Profile        = $null  # Here we will store the reference to the Info object of the profile
    WhatIf         = [bool]$WhatIf
    Force          = [bool]$Force
    Interactive    = -not $Action
    ManualActions  = @()    # Policies that the tool did not (or could not) adjust and need a manual action
    PlannedChanges = 0      # Number of policies to change (Set) or to restore (Restore) in this execution
    AppliedChanges = 0      # Number of policies whose original value was actually restored (Restore)
    System         = $null  # Version and support of Windows and management of the computer (Test and Set)
}

# Function to display message, pause and exit
function Exit-WithPause {
    param(
        [Parameter()]
        [int] $Code = 0
    )

    # Close all file handles
    if ($Global:LogWriter) {
        $Global:LogWriter.Dispose()
    }
    if ($Global:LogFile) {
        $Global:LogFile.Close()
    }
    if ($Global:InfoWriter) {
        $Global:InfoWriter.Dispose()
    }
    if ($Global:InfoFile) {
        $Global:InfoFile.Close()
    }
    if ($Global:Config.SaveResultsAsCSV -and $Global:Info.Action -eq "Test") {
        if ($Global:ResultsWriter) {
            $Global:ResultsWriter.Dispose()
        }
        if ($Global:ResultsFile) {
            $Global:ResultsFile.Close()
        }
    }

    # Remove temp folder and its content
    Remove-Item -Path $tempFolder -Recurse -Force -ErrorAction SilentlyContinue

    if (-not $Quiet) {
        Write-Host "`nPresiona Enter para salir..."
        Read-Host | Out-Null
    }
    exit $Code
}

# Function to display an error message and exit
function Exit-WithError {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,
        [Parameter()]
        [int]$Code = 1
    )
    # -1 means that Global:Info/logs couldn't/shouldn't be saved
    if ($Code -eq -1) {
        Show-Error $Message -NoLog
    }
    elseif ($Code -ne -2 -and $Global:Config -and -not $Global:Config.StopOnProfileError -and $Global:Info.Profile) {
        if (-not $Global:Info.Error) {
            $Global:Info.Error = @()
        }
        $Global:Info.Error += $Message
        Save-GlobalInfo
        Show-Error $Message
        return
    }
    else {
        $Global:Info.Error = $Message
        Save-GlobalInfo
        Show-Error $Message
    }
    # If exited while executing a group, perform a cleanup
    if ($GroupInfo -and $GroupInfo.Status -ne 'Completed') {
        # Close backup file handles
        if ($backupFileWriter) {
            $backupFileWriter.Dispose()
        }
        if ($backupFile) {
            $backupFile.Close()
        }
        # If $backup it's empty, try to remove the file
        if ($backup -and $backup.Count -eq 0 -and $backupTargetPath) {
            Remove-Item -LiteralPath $backupTargetPath -ErrorAction SilentlyContinue
        }
    }
    # If exited while executing a profile, remove the backup folders that were created and hold no policy.
    # The folder being restored is never touched
    if ($ProfileInfo -and $ProfileInfo.Status -ne 'Completed' -and (Get-Command -Name Remove-EmptyBackupFolder -ErrorAction SilentlyContinue)) {
        if ($Global:Info.Action -eq "Set") {
            Remove-EmptyBackupFolder -FolderPath $Global:BackupFolderPath
        }
        Remove-EmptyBackupFolder -FolderPath $Global:PreRestoreFolderPath
    }
    # Negative codes are internal markers: the process always exits with 1 on error
    Exit-WithPause $(if ($Code -lt 1) { 1 } else { $Code })
}

# Function to count the policies that were evaluated and do not comply
function Get-NonCompliantPolicyCount {
    $count = 0
    foreach ($groupName in $Global:PolicyMetaStore.Keys) {
        $groupMeta = $Global:GroupMetaStore[$groupName]
        if (-not $groupMeta -or -not $groupMeta.ShouldExecute -or -not $groupMeta.Initialized) { continue }
        foreach ($policyMeta in $Global:PolicyMetaStore[$groupName].Values) {
            if ($policyMeta.Initialized -and -not $policyMeta.IsValid) { $count++ }
        }
    }
    return $count
}

# Function to show the policies that need a manual action
function Show-ManualActions {
    $actions = @($Global:Info.ManualActions | Where-Object { $_ })
    if ($actions.Count -eq 0) { return }
    Write-Host ""
    Show-Warning "Acciones manuales pendientes ($($actions.Count)):"
    foreach ($a in $actions) {
        Show-Warning "  - [$($a.Group)] [$($a.Policy)] $($a.Reason)"
    }
}

# Function to show the final result of a profile execution and exit with the matching exit code
function Complete-Execution {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ProfileName
    )

    Write-Host ""
    if (-not $Global:Info.Profile -or $Global:Info.Profile.Status -ne 'Completed') {
        Exit-WithError "[$ProfileName] El perfil no se ha ejecutado por completo." -Code -2
    }

    $isWhatIf = $Global:Info.Action -eq "Set" -and $Global:Info.WhatIf
    $actionName = switch ($Global:Info.Action) {
        "Set" { if ($isWhatIf) { "Simulación" } else { "Adecuación" } }
        "Restore" { "Restauración" }
        default { "Comprobación" }
    }

    Show-ManualActions
    $manualCount = @($Global:Info.ManualActions | Where-Object { $_ }).Count

    if ($Global:Info.Action -eq "Test" -and $Global:Config.SaveEvidenceReport) {
        try {
            $evidencePath = Join-Path $logsFolder "$($Global:Info.Timestamp)_$($ProfileName)_evidencias.json"
            $report = New-EvidenceReport -ProfileName $ProfileName -ProfilePath (Join-Path (Join-Path $PSScriptRoot "Profiles") $ProfileName)
            Save-EvidenceReport -Report $report -Path $evidencePath | Out-Null
            Show-Info "Informe de evidencias guardado en: $evidencePath (hash SHA-256 en $evidencePath.sha256)."
        }
        catch {
            Show-Warning "No se ha podido guardar el informe de evidencias: $_"
        }
    }

    # Some settings (user rights, services, security options...) only take effect after a restart. A restore only
    # needs it when some value was actually restored
    $changed = switch ($Global:Info.Action) {
        "Set" { -not $isWhatIf -and $Global:Info.PlannedChanges -gt 0 }
        "Restore" { $Global:Info.AppliedChanges -gt 0 }
        default { $false }
    }
    if ($changed) {
        Write-Host ""
        Show-Warning "Reinicia el equipo para que todos los cambios surtan efecto. Hasta entonces, una comprobación puede mostrar valores que todavía no se aplican."
        try {
            Set-PendingRestartMarker -Path $pendingRestartPath -ProfileName $ProfileName -Action $Global:Info.Action
        }
        catch {
            Show-Warning "No se ha podido guardar el aviso de reinicio pendiente: $_" -NoConsole
        }
    }

    if ($Global:Info.Error) {
        Show-Warning "[$ProfileName] $actionName terminada con errores. Revisa el registro de la ejecución."
        Exit-WithPause 3
    }

    switch ($Global:Info.Action) {
        "Test" {
            $nonCompliant = Get-NonCompliantPolicyCount
            if ($nonCompliant -gt 0) {
                Show-Warning "[$ProfileName] Comprobación completada: $nonCompliant política(s) no cumplen con el perfil."
                Exit-WithPause 2
            }
            # For example, a version of Windows that no longer receives security updates
            if ($manualCount -gt 0) {
                Show-Warning "[$ProfileName] Comprobación completada: quedan $manualCount acción(es) manual(es) pendiente(s)."
                Exit-WithPause 2
            }
        }
        "Restore" {
            if ($manualCount -gt 0) {
                Show-Warning "[$ProfileName] Restauración completada, pero $manualCount política(s) no se han podido restaurar."
                Exit-WithPause 3
            }
        }
        "Set" {
            if ($isWhatIf -and ($Global:Info.PlannedChanges -gt 0 -or $manualCount -gt 0)) {
                $manualText = if ($manualCount -gt 0) { " y quedan $manualCount acción(es) manual(es) pendiente(s)" } else { "" }
                Show-Warning "[$ProfileName] Simulación completada: se ajustarían $($Global:Info.PlannedChanges) política(s)$manualText. No se ha modificado nada."
                Exit-WithPause 2
            }
            if ($manualCount -gt 0) {
                Show-Warning "[$ProfileName] Adecuación completada, pero quedan $manualCount acción(es) manual(es) pendiente(s)."
                Exit-WithPause 2
            }
        }
    }

    Show-Success "[$ProfileName] $actionName completada."
    Exit-WithPause 0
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

    if ($Action) {
        return $true
    }
    Write-Host ""
    Write-Host $Message -ForegroundColor Yellow
    $answer = Read-Host -Prompt "¿Continuar? (S/N)"
    return ($answer -match '^\s*[sSyY]')
}

# Check for profiles' directory and the catalog of policies
if (-not (Test-Path "$PSScriptRoot\Profiles")) {
    Exit-WithError "No se ha encontrado el directorio de perfiles: $PSScriptRoot\Profiles" -Code -1
}
if (-not (Test-Path -LiteralPath "$PSScriptRoot\Policies" -PathType Container)) {
    Exit-WithError "No se ha encontrado el catálogo de políticas: $PSScriptRoot\Policies. La copia de la herramienta está incompleta: vuelve a descargarla." -Code -1
}

# Log directories
$logsRoot = Join-Path $PSScriptRoot ".\Logs"
$logsFolder = Join-Path $logsRoot $Global:Info.MachineId
# Marker that records a Set/Restore that has not been followed by a restart yet
$pendingRestartPath = Join-Path $logsFolder "pending-restart.json"
$Global:PendingRestartPath = $pendingRestartPath

try {
    if (-not (Test-Path $logsRoot)) { New-Item -Path $logsRoot   -ItemType Directory | Out-Null }
    if (-not (Test-Path $logsFolder)) { New-Item -Path $logsFolder -ItemType Directory | Out-Null }
}
catch {
    Exit-WithError -Message "No se ha podido crear el directorio de logs: $logsRoot. $_" -Code -1
}

# Create log file and store it's file stream and writer in global variables
try {
    $logFilePath = Join-Path $logsFolder "$($Global:Info.Timestamp).log"
    $Global:LogFile = [System.IO.File]::Open($logFilePath, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::Read)
    $Global:LogWriter = [System.IO.StreamWriter]::new($Global:LogFile, [System.Text.Encoding]::UTF8)
    $Global:LogWriter.AutoFlush = $true
}
catch {
    Exit-WithError -Message "No se ha podido crear el archivo de log: $logFilePath. $_" -Code -1
}

# Create info file and store it's file stream and writer in global variables
try {
    $infoFilePath = Join-Path $logsFolder "$($Global:Info.Timestamp).json"
    $Global:InfoFile = [System.IO.File]::Open($infoFilePath, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::Read)
    $Global:InfoWriter = [System.IO.StreamWriter]::new($Global:InfoFile, [System.Text.Encoding]::UTF8)
    $Global:InfoWriter.AutoFlush = $true
}
catch {
    Exit-WithError -Message "No se ha podido crear el archivo de información: $infoFilePath. $_" -Code -1
}

# Backup directories
$backupsRoot = Join-Path $PSScriptRoot ".\Backups"
$backupsFolder = Join-Path $backupsRoot $Global:Info.MachineId

try {
    if (-not (Test-Path $backupsRoot)) { New-Item -Path $backupsRoot   -ItemType Directory | Out-Null }
    if (-not (Test-Path $backupsFolder)) { New-Item -Path $backupsFolder -ItemType Directory | Out-Null }
}
catch {
    Exit-WithError -Message "No se ha podido crear el directorio de copias de seguridad: $backupsRoot. $_"
}

# Create a Temp folder
try {
    $tempFolder = Join-Path $PSScriptRoot ".\Temp"
    if (-not (Test-Path $tempFolder)) { New-Item -Path $tempFolder -ItemType Directory | Out-Null }
    $Global:TempFolder = [System.IO.Path]::GetFullPath($tempFolder)
}
catch {
    Exit-WithError -Message "No se ha podido crear el directorio temporal: $tempFolder. $_"
}

Show-Header3Lines "SCRIPT PARA LA ADECUACIÓN AL ENS"
Show-Info "WIN-ENS, versión $(Get-WinEnsVersion)."

# Initialize configuration
Initialize-Configuration -ConfigFile $ConfigFile

# Functions to show the menu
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

# Function to select a profile by listing folders under Profiles\, then execute it
function Select-ExecuteProfile {
    $profilesPath = Join-Path $PSScriptRoot "Profiles"
    $profileFolders = Get-ChildItem $profilesPath -Directory | Sort-Object Name

    if (-not $profileFolders) {
        Exit-WithError "No hay perfiles disponibles en: $profilesPath"
    }

    # If profile is already set, skip selection
    if ($ProfileName) {
        $selectedProfile = $profileFolders | Where-Object { $_.Name -eq $ProfileName }
        if (-not $selectedProfile) {
            Exit-WithError "Perfil no encontrado: $ProfileName"
        }
        $profileName = $selectedProfile.Name
    }
    else {
        Write-Host "`nPerfiles disponibles:"
        Write-Host ""
        for ($i = 0; $i -lt $profileFolders.Count; $i++) {
            Write-Host ("{0}) {1}" -f ($i + 1), $profileFolders[$i].Name) -ForegroundColor DarkCyan
        }
        Write-Host ""
        $selIndex = Read-MenuIndex -Prompt "Selecciona el perfil" -Count $profileFolders.Count
        if ($null -eq $selIndex) {
            return
        }

        $selectedProfile = $profileFolders[$selIndex]
        $profileName = $selectedProfile.Name
    }

    if ($Global:Info.Action -eq "Test") {
        $pendingRestart = Get-PendingRestartMarker -Path $pendingRestartPath
        if ($pendingRestart) {
            Show-Warning "El equipo no se ha reiniciado desde la última vez que se aplicó o restauró un perfil ($($pendingRestart.ProfileName), $($pendingRestart.TimeUtc.ToLocalTime().ToString('g'))). Algunos resultados pueden no reflejar todavía esos cambios."
        }
    }

    if ($Global:Info.Action -eq "Test" -and $Global:Config.SaveResultsAsCSV) {
        try {
            $resultsFilePath = Join-Path $logsFolder "$($Global:Info.Timestamp)_$profileName.csv"
            $Global:ResultsFile = [System.IO.File]::Open($resultsFilePath, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::Read)
            $Global:ResultsWriter = [System.IO.StreamWriter]::new($Global:ResultsFile, [System.Text.Encoding]::UTF8)
            $Global:ResultsWriter.AutoFlush = $true
            $Global:ResultsWriter.WriteLine("Grupo,Política,Medida ENS,Descripción,Esperado,Actual,Correcto")
        }
        catch {
            Exit-WithError -Message "No se ha podido crear el archivo de resultados: $resultsFilePath. $_"
        }
    }
    elseif ($Global:Info.Action -eq "Set") {
        # The folder is created only when there is something to back up. A simulation does not create anything
        $Global:BackupFolderPath = if ($Global:Info.WhatIf) { $null } else { Join-Path $backupsFolder "$($Global:Info.Timestamp)`_$profileName" }
    }

    # The version of Windows and the management of the computer are checked before testing or applying a profile
    $Global:Info.System = Invoke-SystemChecks

    Invoke-Profile -ProfileName $profileName

    if ($Global:Info.Profile -and $Global:Info.Profile.Status -eq 'Cancelled') {
        Clear-CancelledExecution
        return
    }

    Complete-Execution -ProfileName $profileName
}

# Function to forget a cancelled profile execution, so that the next action of the menu starts clean
function Clear-CancelledExecution {
    Write-Host "Operación cancelada."
    $Global:Info.Profile = $null
    $Global:Info.Error = ''
    Save-GlobalInfo
}

# Function to restore a backup
function Restore-Backup {
    $backups = @(Get-BackupList -BackupsFolder $backupsFolder)
    if ($backups.Count -eq 0) {
        Exit-WithError "No hay copias de seguridad disponibles para este equipo."
    }

    # If backup is already set, skip selection
    if ($Action -eq "RestoreLast") {
        # The newest copy taken when applying a profile: copies taken before a restore are skipped, so that
        # the last application is undone instead of restoring an already adjusted state
        $selectedBackup = Get-LatestApplyBackup -BackupsFolder $backupsFolder
        if (-not $selectedBackup) {
            Exit-WithError "No hay ninguna copia de una aplicación de perfil con políticas que restaurar."
        }
    }
    elseif ($BackupName) {
        $selectedBackup = $backups | Where-Object { $_.Name -eq $BackupName } | Select-Object -First 1
        if (-not $selectedBackup) {
            Exit-WithError "Copia de seguridad no encontrada: $BackupName"
        }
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
    }

    # Integrity check. A copy with errors is only restored if the user confirms it in an interactive execution
    $integrity = Test-BackupIntegrity -FolderPath $selectedBackup.FullName
    foreach ($warning in $integrity.Warnings) {
        Show-Warning "[$($selectedBackup.Name)] $warning"
    }
    if ($integrity.Errors.Count -gt 0) {
        foreach ($problem in $integrity.Errors) {
            Show-Error "[$($selectedBackup.Name)] $problem"
        }
        if (-not $Global:Info.Interactive) {
            Exit-WithError "La copia de seguridad '$($selectedBackup.Name)' no ha superado la comprobación de integridad, por lo que no se restaurará."
        }
        if (-not (Confirm-Execution "La copia de seguridad no ha superado la comprobación de integridad. Restaurarla puede aplicar valores que no proceden de este equipo o que han sido modificados.")) {
            Write-Host "Operación cancelada."
            return
        }
    }

    if (-not (Confirm-Execution "Se va a restaurar en este equipo la copia '$($selectedBackup.Name)' (perfil '$profileName', $($selectedBackup.PolicyCount) política(s)). Antes se guardará una copia del estado actual.")) {
        Write-Host "Operación cancelada."
        return
    }

    $Global:BackupFolderPath = $selectedBackup.FullName
    $Global:PreRestoreFolderPath = Join-Path $backupsFolder "$($Global:Info.Timestamp)`_$profileName"
    Show-Info -Message "Restaurando copia de seguridad: $($Global:BackupFolderPath)" -NoConsole

    Invoke-Profile -ProfileName $profileName

    if ($Global:Info.Profile -and $Global:Info.Profile.Status -eq 'Cancelled') {
        Clear-CancelledExecution
        return
    }

    Complete-Execution -ProfileName $profileName
}

# If action is already set, skip the action menu
if ($Action) {
    $Global:Info.Action = if ($Action -eq "RestoreLast") { "Restore" } else { $Action }
    Save-GlobalInfo
    switch ($Global:Info.Action) {
        "Test" { Select-ExecuteProfile }
        "Set" { Select-ExecuteProfile }
        "Restore" { Restore-Backup }
    }
    # The functions above only return if the selection was cancelled
    Exit-WithPause 1
}

# Main loop to show the action menu and execute actions
do {
    $choice = Show-ActionMenu
    switch ($choice) {
        "1" {
            $Global:Info.Action = "Test"
            Save-GlobalInfo
            Select-ExecuteProfile
        }
        "2" {
            $Global:Info.Action = "Set"
            $Global:Info.WhatIf = $true
            Save-GlobalInfo
            Select-ExecuteProfile
            $Global:Info.WhatIf = $false
        }
        "3" {
            $Global:Info.Action = "Set"
            $Global:Info.WhatIf = $false
            Save-GlobalInfo
            Select-ExecuteProfile
        }
        "4" {
            $Global:Info.Action = "Restore"
            Save-GlobalInfo
            Restore-Backup
        }
        "5" {
            $Global:Info.Action = "Config"
            Save-GlobalInfo
            Show-Config -ConfigFile $ConfigFile
        }
        "6" {
            $Global:Info.Action = "Config"
            Save-GlobalInfo
            Initialize-Configuration -ConfigFile $ConfigFile
        }
        "7" { Exit-WithPause }
        default {
            Write-Host "Acción no válida. Intenta de nuevo."
        }
    }
    # Every completed action exits the script, so reaching this point means it was cancelled or it was a configuration action
} while ($true)