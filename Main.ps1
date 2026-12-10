###############################################################################
# Main.ps1
# Main entry point for the script. It checks the environment (64-bit
# PowerShell, elevation and install location), loads the WinEns module and runs
# Invoke-WinEns
###############################################################################

# Non-interactive CLI
param(
    [ValidateSet('Test', 'Set', 'Restore', 'RestoreLast')]
    [string]$Action,
    [Parameter()]
    [string]$ProfileName,
    [Parameter()]
    [string]$BackupName,
    # Relative to the folder of the tool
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
#       applied (-WhatIf), manual actions that the tool did not perform (Set), or policies and groups that were
#       skipped because they are missing from config.json (Test and Set)
#   3 = the action (Test, -WhatIf, Set or Restore) completed with errors (only when StopOnProfileError is disabled),
#       or Restore completed but some policies could not be restored

# Helpers that run before the module is loaded: argument quoting, path checks and the install location check. This is
# the only file of the tool that is loaded before its permissions are checked
. "$PSScriptRoot\Modules\WinEns\Private\InstallSecurity.ps1"

# State of the console, restored when the script ends
$originalConsole = @{}
try {
    $originalConsole.OutputEncoding = [Console]::OutputEncoding
    $originalConsole.InputEncoding = [Console]::InputEncoding
}
catch {
    Write-Verbose "No se ha podido leer la codificación de la consola: $_"
}
foreach ($name in @('ForegroundColor', 'BackgroundColor', 'WindowTitle')) {
    try { $originalConsole[$name] = $Host.UI.RawUI.$name } catch { Write-Verbose "No se ha podido leer ${name}: $_" }
}

# Restores the encoding, colours and title of the console. Never throws
function Restore-ConsoleState {
    if ($null -ne $originalConsole.OutputEncoding) {
        try { [Console]::OutputEncoding = $originalConsole.OutputEncoding } catch { Write-Verbose "No se ha podido restaurar la codificación de salida: $_" }
    }
    if ($null -ne $originalConsole.InputEncoding) {
        try { [Console]::InputEncoding = $originalConsole.InputEncoding } catch { Write-Verbose "No se ha podido restaurar la codificación de entrada: $_" }
    }
    foreach ($name in @('ForegroundColor', 'BackgroundColor', 'WindowTitle')) {
        if ($null -ne $originalConsole[$name]) {
            try { $Host.UI.RawUI.$name = $originalConsole[$name] } catch { Write-Verbose "No se ha podido restaurar ${name}: $_" }
        }
    }
}

# True if the script must wait for Enter before ending: only when the user can see the window and answer. A scheduled
# task, a management agent (Intune, RMM...) or redirected input would wait forever
function Test-PauseAtExit {
    if ($Quiet) { return $false }
    if (-not [Environment]::UserInteractive) { return $false }
    try {
        return -not [Console]::IsInputRedirected
    }
    catch {
        return $true
    }
}

# Ends the script with an exit code, after the optional pause, restoring the console
function Exit-Main {
    param(
        [Parameter(Mandatory = $true)]
        [int]$Code,
        [Parameter()]
        [switch]$Pause
    )
    if ($Pause -and (Test-PauseAtExit)) {
        Write-Host "`nPresiona Enter para salir..."
        Read-Host | Out-Null
    }
    Restore-ConsoleState
    exit $Code
}

# Command line to launch this script again with the same parameters (64-bit or elevated). Each value is quoted
function Get-RelaunchArgumentLine {
    $arguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (ConvertTo-CommandLineArgument -Value $PSCommandPath))
    if ($Action) { $arguments += @('-Action', (ConvertTo-CommandLineArgument -Value $Action)) }
    if ($ProfileName) { $arguments += @('-ProfileName', (ConvertTo-CommandLineArgument -Value $ProfileName)) }
    if ($BackupName) { $arguments += @('-BackupName', (ConvertTo-CommandLineArgument -Value $BackupName)) }
    if ($ConfigFile -and $ConfigFile -ne "config.json") { $arguments += @('-ConfigFile', (ConvertTo-CommandLineArgument -Value $ConfigFile)) }
    if ($Quiet) { $arguments += '-Quiet' }
    if ($RepairPermissions) { $arguments += '-RepairPermissions' }
    if ($WhatIf) { $arguments += '-WhatIf' }
    if ($Force) { $arguments += '-Force' }
    return ($arguments -join ' ')
}

# -WhatIf simulates the application of a profile
if ($WhatIf) {
    if (-not $Action) {
        $Action = 'Set'
    }
    elseif ($Action -ne 'Set') {
        Write-Host "-WhatIf solo se puede usar para simular la aplicación de un perfil (-Action Set)." -ForegroundColor Red
        Exit-Main -Code 1
    }
}

# Names of profiles and backups never contain double quotes, and neither do Windows paths: a value with them is an
# error, and it could not be passed safely to the relaunched process
foreach ($value in @($ProfileName, $BackupName, $ConfigFile)) {
    if ("$value".Contains('"')) {
        Write-Host "Los parámetros -ProfileName, -BackupName y -ConfigFile no pueden contener comillas dobles." -ForegroundColor Red
        Exit-Main -Code 1
    }
}

[Console]::OutputEncoding = [Text.Encoding]::UTF8
[Console]::InputEncoding = [Text.Encoding]::UTF8

# A 32-bit PowerShell on a 64-bit Windows sees redirected registry keys (WOW6432Node) and folders (SysWOW64): the
# script is launched again with the 64-bit PowerShell, in the same console, and its exit code is returned
if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
    $nativeHost = Join-Path $env:WINDIR 'sysnative\WindowsPowerShell\v1.0\powershell.exe'
    if ($PSVersionTable.PSEdition -eq 'Core' -and $env:ProgramW6432) {
        $pwsh64 = Join-Path $env:ProgramW6432 'PowerShell\7\pwsh.exe'
        if (Test-Path -LiteralPath $pwsh64 -PathType Leaf) { $nativeHost = $pwsh64 }
    }
    if (-not (Test-Path -LiteralPath $nativeHost -PathType Leaf)) {
        Write-Host "La herramienta se está ejecutando con PowerShell de 32 bits y no se encuentra PowerShell de 64 bits ($nativeHost). Ejecútala con PowerShell de 64 bits." -ForegroundColor Red
        Exit-Main -Code 1
    }
    Write-Host "PowerShell de 32 bits detectado: se vuelve a lanzar la herramienta con PowerShell de 64 bits..."
    try {
        $child = Start-Process -FilePath $nativeHost -ArgumentList (Get-RelaunchArgumentLine) -NoNewWindow -Wait -PassThru -ErrorAction Stop
        $childCode = if ($null -ne $child.ExitCode) { [int]$child.ExitCode } else { 1 }
    }
    catch {
        Write-Host "No se ha podido lanzar PowerShell de 64 bits: $_" -ForegroundColor Red
        $childCode = 1
    }
    Exit-Main -Code $childCode
}

# Privilege check
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (!$currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "Se requieren privilegios de administrador. Elevando..."
    # The same PowerShell (Windows PowerShell or PowerShell 7) that runs this script
    $hostPath = if ($PSVersionTable.PSEdition -eq 'Core') { Join-Path $PSHOME 'pwsh.exe' } else { Join-Path $PSHOME 'powershell.exe' }
    if (-not (Test-Path -LiteralPath $hostPath -PathType Leaf)) { $hostPath = 'powershell.exe' }

    # Wait for the elevated process so that its exit code can be returned to the caller
    try {
        $elevated = Start-Process -FilePath $hostPath -Verb RunAs -ArgumentList (Get-RelaunchArgumentLine) -Wait -PassThru -ErrorAction Stop
        $elevatedCode = if ($null -ne $elevated.ExitCode) { [int]$elevated.ExitCode } else { 1 }
    }
    catch {
        Write-Host "No se ha podido elevar la ejecución: $_" -ForegroundColor Red
        $elevatedCode = 1
    }
    Exit-Main -Code $elevatedCode
}

# Set window size
# $windowWidth = 80
# $windowHeight = 40
# $bufferWidth = [Math]::Max($windowWidth, 120) # Must be at least 120 and >= $windowWidth
# $bufferHeight = 1000 # Scrollable lines
# $host.UI.RawUI.BufferSize = New-Object Management.Automation.Host.Size($bufferWidth, $bufferHeight)
# $host.UI.RawUI.WindowSize = New-Object Management.Automation.Host.Size($windowWidth, $windowHeight)

# Customize window
try {
    $Host.UI.RawUI.BackgroundColor = "Black"
    $Host.UI.RawUI.ForegroundColor = "White"
    $Host.UI.RawUI.WindowTitle = "Script para la adecuación al ENS - PowerShell"
}
catch {
    Write-Verbose "No se ha podido personalizar la ventana: $_"
}
Clear-Host

# Check that non-administrators cannot modify the tool before loading any other of its code or data. A non-interactive
# execution stops if other users can rename a folder that contains the tool, unless -Force is used
if (-not (Assert-InstallLocationSecurity -Root $PSScriptRoot -Repair:$RepairPermissions -NonInteractive:([bool]$Action) -Force:$Force)) {
    Exit-Main -Code 1 -Pause
}

# Load the module and run the tool. The module never calls 'exit': every execution ends with the 'WinEns.Exit'
# error, which carries the exit code in its TargetObject
$code = 1
try {
    Import-Module "$PSScriptRoot\Modules\WinEns\WinEns.psd1" -Force -ErrorAction Stop

    # -Action is only passed when it has a value: an empty value does not belong to its set of valid values
    $invokeParameters = @{
        ProfileName = $ProfileName
        BackupName  = $BackupName
        ConfigFile  = $ConfigFile
        Quiet       = [bool]$Quiet
        Simulate    = [bool]$WhatIf
        Force       = [bool]$Force
    }
    if ($Action) { $invokeParameters.Action = $Action }

    Invoke-WinEns @invokeParameters
}
catch {
    if ("$($_.FullyQualifiedErrorId)" -like 'WinEns.Exit*') {
        $exitCode = 1
        $code = if ([int]::TryParse("$($_.TargetObject)", [ref]$exitCode)) { $exitCode } else { 1 }
    }
    else {
        Write-Host "Error inesperado: $_" -ForegroundColor Red
        $code = 1
    }
}
finally {
    # The state of the execution lives in the module: removing it leaves nothing behind in the session. The console is
    # restored here too, so that Ctrl+C does not leave it changed
    Remove-Module -Name WinEns -Force -ErrorAction SilentlyContinue
    Restore-ConsoleState
}

Exit-Main -Code $code -Pause
