###############################################################################
# SystemInfo.ps1
# Windows version, support lifecycle and management of the computer (domain,
# Microsoft Entra ID, MDM). Used to warn about situations in which applying a
# profile is not enough (ENS op.exp.4: the system must receive security
# updates) or in which the changes of the tool would be overwritten.
###############################################################################

# Families of editions, from Win32_OperatingSystem.OperatingSystemSKU (GetProductInfo). Unknown SKUs are not guessed
$Script:WinEnsSkuFamilies = @{
  HomePro    = @(98, 99, 100, 101, 48, 49, 161, 162, 164)
  Enterprise = @(4, 27, 70, 72, 84, 121, 122, 175, 188)
  Ltsc       = @(125, 126, 129, 130)
  IoTLtsc    = @(191)
}
# Home editions: the commercial ESU program, the one for organizations, does not cover them
$Script:WinEnsHomeSkus = @(98, 99, 100, 101)

# End of security updates of each Windows client release, by build and family of editions (Microsoft lifecycle and
# release information pages, checked on 2026-12-08). Review this table when Microsoft publishes a new release
$Script:WinEnsLifecycle = @(
  # Windows 11
  [PSCustomObject]@{ Build = 22000; Release = 'Windows 11 21H2'; HomePro = '2023-10-10'; Enterprise = '2024-10-08' }
  [PSCustomObject]@{ Build = 22621; Release = 'Windows 11 22H2'; HomePro = '2024-10-08'; Enterprise = '2025-10-14' }
  [PSCustomObject]@{ Build = 22631; Release = 'Windows 11 23H2'; HomePro = '2025-11-11'; Enterprise = '2026-11-10' }
  [PSCustomObject]@{ Build = 26100; Release = 'Windows 11 24H2'; HomePro = '2026-10-13'; Enterprise = '2027-10-12'; Ltsc = '2029-10-09'; IoTLtsc = '2034-10-10'; LtscRelease = 'Windows 11 Enterprise LTSC 2024' }
  [PSCustomObject]@{ Build = 26200; Release = 'Windows 11 25H2'; HomePro = '2027-10-12'; Enterprise = '2028-10-10' }
  [PSCustomObject]@{ Build = 26300; Release = 'Windows 11 26H2'; HomePro = '2028-10-10'; Enterprise = '2029-10-09' }
  [PSCustomObject]@{ Build = 28000; Release = 'Windows 11 26H1'; HomePro = '2028-03-14'; Enterprise = '2029-03-13' }
  # Windows 10: once their support ends, 22H2 and some LTSC/LTSB releases only receive updates with the commercial
  # Extended Security Updates (ESU) program until EsuEnd (its last year). Enrollment cannot be checked reliably
  [PSCustomObject]@{ Build = 19045; Release = 'Windows 10 22H2'; HomePro = '2025-10-14'; Enterprise = '2025-10-14'; EsuEnd = @{ HomePro = '2028-10-10'; Enterprise = '2028-10-10' } }
  [PSCustomObject]@{ Build = 19044; Release = 'Windows 10 21H2'; HomePro = '2023-06-13'; Enterprise = '2024-06-11'; Ltsc = '2027-01-12'; IoTLtsc = '2032-01-13'; LtscRelease = 'Windows 10 Enterprise LTSC 2021'; EsuEnd = @{ Ltsc = '2030-01-08' } }
  [PSCustomObject]@{ Build = 17763; Release = 'Windows 10 1809'; Ltsc = '2029-01-09'; IoTLtsc = '2029-01-09'; LtscRelease = 'Windows 10 Enterprise LTSC 2019' }
  [PSCustomObject]@{ Build = 14393; Release = 'Windows 10 1607'; Ltsc = '2026-10-13'; IoTLtsc = '2026-10-13'; LtscRelease = 'Windows 10 Enterprise LTSB 2016'; EsuEnd = @{ Ltsc = '2029-10-09'; IoTLtsc = '2029-10-09' } }
)

# Reads the raw value of MachineGuid from the 64-bit view of the registry: a 32-bit process would otherwise read the
# redirected WOW6432Node key, where it does not exist. Returns $null if it cannot be read
function Read-MachineGuidValue {
  $value = $null
  $baseKey = $null
  $key = $null
  try {
    $view = if ([Environment]::Is64BitOperatingSystem) { [Microsoft.Win32.RegistryView]::Registry64 } else { [Microsoft.Win32.RegistryView]::Default }
    $baseKey = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, $view)
    $key = $baseKey.OpenSubKey('SOFTWARE\Microsoft\Cryptography')
    if ($key) { $value = $key.GetValue('MachineGuid') }
  }
  catch {
    Write-Verbose "No se ha podido leer MachineGuid: $_"
  }
  finally {
    if ($key) { $key.Dispose() }
    if ($baseKey) { $baseKey.Dispose() }
  }
  return $value
}

# Returns the identifier of the computer (MachineGuid), or $null if it cannot be read or is not a valid identifier: it
# names the folders of the logs and backups, so it must not contain separators or other characters
function Get-WinEnsMachineId {
  $value = Read-MachineGuidValue
  $text = "$value".Trim()
  if ($text -cmatch '\A[A-Za-z0-9{}-]{1,64}\z') { return $text }
  return $null
}

# Returns the account that runs the tool: name and SID (ENS op.exp.8: who executed each action)
function Get-WinEnsOperator {
  try {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    return [ordered]@{ Name = "$($identity.Name)"; Sid = "$($identity.User.Value)" }
  }
  catch {
    return [ordered]@{ Name = "$env:USERDOMAIN\$env:USERNAME"; Sid = '' }
  }
}

# Text of the support of Windows for the CSV file of results: release and status
function Get-WindowsSupportText {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Support
  )
  $status = "$(Get-PropertyValue $Support 'Status')"
  $release = "$(Get-PropertyValue $Support 'Release')"
  $endDate = Get-PropertyValue $Support 'EndDate'
  $endText = if ($endDate -is [datetime]) { $endDate.ToString('dd/MM/yyyy') } else { '' }
  $statusText = switch ($status) {
    'Supported' { "con soporte hasta el $endText" }
    'Ending' { "con soporte hasta el $endText (menos de 90 días)" }
    'Esu' { "solo con actualizaciones extendidas (ESU); el soporte general terminó el $endText" }
    'Unsupported' { "sin soporte desde el $endText" }
    default { 'ciclo de vida desconocido' }
  }
  if ($release) { return "$release, $statusText" }
  return $statusText
}

# Reads the version of Windows. Returns $null if it cannot be read
function Get-WindowsVersionInfo {
  try {
    $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    $cv = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
    # Values that may not exist in every release are read with Get-PropertyValue (StrictMode)
    $ubr = Get-PropertyValue $cv 'UBR'
    return [PSCustomObject]@{
      Caption        = "$($os.Caption)".Trim()
      Build          = [int]$os.BuildNumber
      Revision       = $(if ($null -ne $ubr) { [int]$ubr } else { $null })
      DisplayVersion = "$(Get-PropertyValue $cv 'DisplayVersion')"
      EditionId      = "$(Get-PropertyValue $cv 'EditionID')"
      Sku            = [int]$os.OperatingSystemSKU
      ProductType    = [int]$os.ProductType
    }
  }
  catch {
    return $null
  }
}

# Classifies the support of a version of Windows on a date. Status: Supported, Ending (less than 90 days left),
# Unsupported, Esu (only supported with Extended Security Updates) or Unknown
function Get-WindowsSupportStatus {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$VersionInfo,
    [Parameter()]
    [datetime]$Date = (Get-Date)
  )

  $result = [PSCustomObject]@{ Status = 'Unknown'; Release = $null; EndDate = $null; Message = $null }
  if ($null -eq $VersionInfo) {
    $result.Message = 'No se ha podido leer la versión de Windows. Comprueba que el equipo sigue recibiendo actualizaciones de seguridad.'
    return $result
  }
  if ($VersionInfo.ProductType -ne 1) {
    $result.Message = "La herramienta está pensada para Windows cliente, no para '$($VersionInfo.Caption)'."
    return $result
  }

  $family = $null
  foreach ($name in @('HomePro', 'Enterprise', 'Ltsc', 'IoTLtsc')) {
    if ($Script:WinEnsSkuFamilies[$name] -contains $VersionInfo.Sku) { $family = $name; break }
  }
  # Each entry only has the families of its release, so they are read with Get-PropertyValue (StrictMode)
  $entry = $Script:WinEnsLifecycle | Where-Object { $_.Build -eq $VersionInfo.Build } | Select-Object -First 1
  if ($null -eq $entry -or $null -eq $family -or -not (Get-PropertyValue $entry $family)) {
    $result.Message = "No se reconoce el ciclo de vida de '$($VersionInfo.Caption)' (compilación $($VersionInfo.Build), SKU $($VersionInfo.Sku)). Comprueba en la web de Microsoft que sigue recibiendo actualizaciones de seguridad."
    return $result
  }

  $ltscRelease = Get-PropertyValue $entry 'LtscRelease'
  $result.Release = if ($family -in @('Ltsc', 'IoTLtsc') -and $ltscRelease) { $ltscRelease } else { $entry.Release }
  $result.EndDate = [datetime]::ParseExact((Get-PropertyValue $entry $family), 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
  $endText = $result.EndDate.ToString('dd/MM/yyyy')
  $daysLeft = ($result.EndDate.Date - $Date.Date).TotalDays

  $esuEnd = $null
  $esuEndDates = Get-PropertyValue $entry 'EsuEnd'
  if ($esuEndDates -and $esuEndDates[$family]) {
    $esuEnd = [datetime]::ParseExact($esuEndDates[$family], 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
  }
  $isHome = $family -eq 'HomePro' -and $Script:WinEnsHomeSkus -contains $VersionInfo.Sku
  if ($daysLeft -lt 0 -and $esuEnd -and $isHome -and $Date.Date -le $esuEnd) {
    $result.Status = 'Unsupported'
    $result.Message = "$($result.Release) dejó de recibir actualizaciones de seguridad el $endText. Las ediciones Home no pueden acogerse al programa de actualizaciones extendidas (ESU) para organizaciones: actualiza el equipo a una versión con soporte (ENS op.exp.4)."
  }
  elseif ($daysLeft -lt 0 -and $esuEnd -and $Date.Date -le $esuEnd) {
    $result.Status = 'Esu'
    $result.Message = "$($result.Release) dejó de recibir actualizaciones el $endText y solo las recibe con el programa de actualizaciones extendidas (ESU), como máximo hasta el $($esuEnd.ToString('dd/MM/yyyy')). Comprueba que el equipo está inscrito o actualízalo a una versión con soporte (ENS op.exp.4)."
  }
  elseif ($daysLeft -lt 0) {
    $result.Status = 'Unsupported'
    $result.Message = "$($result.Release) dejó de recibir actualizaciones de seguridad el $endText. Actualiza el equipo a una versión con soporte (ENS op.exp.4)."
  }
  elseif ($daysLeft -lt 90) {
    $result.Status = 'Ending'
    $result.Message = "$($result.Release) dejará de recibir actualizaciones de seguridad el $endText. Planifica la actualización del equipo (ENS op.exp.4)."
  }
  else {
    $result.Status = 'Supported'
    $result.Message = "$($result.Release) recibe actualizaciones de seguridad hasta el $endText."
  }
  return $result
}

# Detects whether the computer is managed by a domain, Microsoft Entra ID or an MDM. Their policies overwrite the
# changes of the tool, and they are the right way to apply the guides on those computers
function Get-ComputerManagement {
  $result = [PSCustomObject]@{ Domain = $null; EntraJoined = $false; Mdm = $false }
  try {
    $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
    if ($cs.PartOfDomain) { $result.Domain = "$($cs.Domain)" }
  }
  catch {
    # Without WMI the domain is not reported; the other checks still run
    Write-Verbose "No se ha podido consultar si el equipo está unido a un dominio: $_"
  }
  # A computer joined to Microsoft Entra ID has its join information under CloudDomainJoin
  $joinInfo = 'HKLM:\SYSTEM\CurrentControlSet\Control\CloudDomainJoin\JoinInfo'
  if (Test-Path -LiteralPath $joinInfo) {
    $result.EntraJoined = @(Get-ChildItem -LiteralPath $joinInfo -ErrorAction SilentlyContinue).Count -gt 0
  }
  # MDM enrollments have a provider and a user or server under Enrollments
  $enrollments = 'HKLM:\SOFTWARE\Microsoft\Enrollments'
  if (Test-Path -LiteralPath $enrollments) {
    $result.Mdm = @(Get-ChildItem -LiteralPath $enrollments -ErrorAction SilentlyContinue | Where-Object {
        $p = Get-ItemProperty -LiteralPath $_.PSPath -ErrorAction SilentlyContinue
        # EnrollmentState 1 is an active enrollment; entries of removed enrollments may remain. The values of each
        # enrollment vary, so they are read with Get-PropertyValue (StrictMode)
        $state = Get-PropertyValue $p 'EnrollmentState'
        (Get-PropertyValue $p 'ProviderID') -and ((Get-PropertyValue $p 'UPN') -or (Get-PropertyValue $p 'DiscoveryServiceFullURL')) -and ($null -eq $state -or $state -eq 1)
      }).Count -gt 0
  }
  return $result
}

# Shows the warnings about the version of Windows and the management of the computer, and returns the information for
# the reports. Invoke-Profile reports a version of Windows that no longer receives security updates as a manual action
function Invoke-SystemChecks {
  $version = Get-WindowsVersionInfo
  $support = Get-WindowsSupportStatus -VersionInfo $version
  $management = Get-ComputerManagement

  switch ($support.Status) {
    'Supported' { Show-Info -Message $support.Message -NoConsole }
    'Ending' { Show-Warning $support.Message }
    'Unknown' { Show-Warning $support.Message }
    default { Show-Warning $support.Message }
  }

  $managedBy = @()
  if ($management.Domain) { $managedBy += "el dominio '$($management.Domain)'" }
  if ($management.EntraJoined) { $managedBy += 'Microsoft Entra ID' }
  if ($management.Mdm) { $managedBy += 'una MDM (por ejemplo, Intune)' }
  if ($managedBy.Count -gt 0) {
    Show-Warning "El equipo está gestionado por $($managedBy -join ', '). La herramienta está pensada para equipos independientes: las directivas de esa gestión pueden sustituir sus cambios, y son la vía adecuada para aplicar las guías del CCN en estos equipos."
  }

  return [PSCustomObject]@{ Version = $version; Support = $support; Management = $management }
}
