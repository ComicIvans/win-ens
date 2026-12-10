###############################################################################
# SafeOperation.ps1
# Comprobaciones para aplicar un perfil sin perder el acceso al equipo:
# detección de sesiones de Escritorio remoto y de máquinas virtuales, punto de
# restauración del sistema y aviso de reinicio pendiente.
###############################################################################

# Returns $true if the current session is a Remote Desktop session. The elevated process does not always inherit
# SESSIONNAME, so GetSystemMetrics(SM_REMOTESESSION) is checked first
function Test-RemoteDesktopSession {
  try {
    if (-not ('WinEns.NativeMethods' -as [type])) {
      Add-Type -Namespace WinEns -Name NativeMethods -MemberDefinition '[DllImport("user32.dll")] public static extern int GetSystemMetrics(int nIndex);' -ErrorAction Stop
    }
    if ([WinEns.NativeMethods]::GetSystemMetrics(0x1000) -ne 0) { return $true }
  }
  catch { Write-Verbose "GetSystemMetrics no disponible: $_" }
  return ($env:SESSIONNAME -like 'RDP-*')
}

# Returns a description of the virtualization platform ("<manufacturer> <model>") if this computer is a virtual machine,
# or $null otherwise. HypervisorPresent is not used because it is also true on physical computers with Hyper-V or VBS
function Get-VirtualizationPlatform {
  try {
    $computer = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
  }
  catch {
    return $null
  }
  $description = ("{0} {1}" -f $computer.Manufacturer, $computer.Model).Trim()
  if ($description -match 'Virtual Machine|VMware|VirtualBox|innotek|QEMU|KVM|Xen|Parallels|Bochs|BHYVE|Amazon EC2|Google Compute Engine|OpenStack|Nutanix') {
    return $description
  }
  return $null
}

# Creates a system restore point and checks that Windows has actually created it: by default Windows only creates one
# every 24 hours, and returns success without creating it. System Protection is never enabled by this function
function New-SystemRestorePoint {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Description
  )

  try {
    $before = @(Get-CimInstance -Namespace root/default -ClassName SystemRestore -ErrorAction Stop | ForEach-Object { [long]$_.SequenceNumber })
    $lastBefore = if ($before.Count) { ($before | Measure-Object -Maximum).Maximum } else { -1 }

    $result = Invoke-CimMethod -Namespace root/default -ClassName SystemRestore -MethodName CreateRestorePoint -ErrorAction Stop -Arguments @{
      Description      = $Description
      RestorePointType = [uint32]12   # MODIFY_SETTINGS
      EventType        = [uint32]100  # BEGIN_SYSTEM_CHANGE
    }
    if ($result.ReturnValue -ne 0) {
      return [PSCustomObject]@{ Created = $false; Message = "Windows ha devuelto el código $($result.ReturnValue). Puede que la protección del sistema esté desactivada en la unidad del sistema." }
    }

    $after = @(Get-CimInstance -Namespace root/default -ClassName SystemRestore -ErrorAction Stop | ForEach-Object { [long]$_.SequenceNumber })
    $lastAfter = if ($after.Count) { ($after | Measure-Object -Maximum).Maximum } else { -1 }
    if ($lastAfter -le $lastBefore) {
      return [PSCustomObject]@{ Created = $false; Message = 'Windows no ha creado un punto nuevo: por defecto solo crea uno cada 24 horas, o la protección del sistema está desactivada.' }
    }
    return [PSCustomObject]@{ Created = $true; Message = "Punto de restauración creado (nº $lastAfter)." }
  }
  catch {
    return [PSCustomObject]@{ Created = $false; Message = "No se ha podido crear el punto de restauración: $_" }
  }
}

# Returns the time of the last boot in UTC, or $null if it cannot be read
function Get-LastBootTimeUtc {
  try {
    return (Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop).LastBootUpTime.ToUniversalTime()
  }
  catch {
    return $null
  }
}

# Records that settings have been applied or restored and will not be fully in effect until the computer restarts
function Set-PendingRestartMarker {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path,
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter(Mandatory = $true)]
    [string]$Action
  )
  $marker = [ordered]@{
    TimeUtc     = [DateTime]::UtcNow.ToString('o')
    ProfileName = $ProfileName
    Action      = $Action
  }
  [System.IO.File]::WriteAllText($Path, ($marker | ConvertTo-Json), [System.Text.UTF8Encoding]::new($false))
}

# Returns the pending restart marker if the computer has not restarted since it was written, or $null otherwise.
# A marker older than the last boot is removed
function Get-PendingRestartMarker {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path,
    [Parameter()]
    [AllowNull()]
    [object]$LastBootTimeUtc = (Get-LastBootTimeUtc)
  )

  if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }
  try {
    # A marker without TimeUtc throws (StrictMode) and is treated as unreadable, as in 2.0.0
    $marker = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
    # PowerShell 7 already converts ISO 8601 strings into dates when reading JSON; Windows PowerShell does not
    $markerTime = if ($marker.TimeUtc -is [DateTime]) {
      if ($marker.TimeUtc.Kind -eq [DateTimeKind]::Unspecified) { [DateTime]::SpecifyKind($marker.TimeUtc, [DateTimeKind]::Utc) } else { $marker.TimeUtc.ToUniversalTime() }
    }
    else {
      [DateTime]::Parse("$($marker.TimeUtc)", [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::RoundtripKind).ToUniversalTime()
    }
  }
  catch {
    Remove-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    return $null
  }
  if ($null -ne $LastBootTimeUtc -and $LastBootTimeUtc -gt $markerTime) {
    Remove-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    return $null
  }
  return [PSCustomObject]@{
    TimeUtc     = $markerTime
    ProfileName = "$(Get-PropertyValue $marker 'ProfileName')"
    Action      = "$(Get-PropertyValue $marker 'Action')"
  }
}
