###############################################################################
# BitLocker_OSVolume.ps1
# BitLocker: cifrado de la unidad del sistema con XTS-AES 256 y PIN de arranque
###############################################################################
# The FVE registry values of the guide (group MP_SI_2) are Registry policies; this policy encrypts the operating
# system volume. It only acts in an interactive execution that applies the profile (never with -Simulate nor with
# -Action), after asking the operator for a confirmation, the startup PIN (twice) and the folder where the recovery
# password is saved.
# Secrets: the recovery password and the PIN are never written to the log, the run JSON, the backups or the evidence
# report. The recovery password is written only to a new file in the folder the operator chooses (outside the folder
# of the tool) and shown once on screen.
# Windows' BitLocker module is never used: it passes the recovery passwords of the volume to New-Object (Get-BitLockerVolume,
# which Enable-BitLocker and Resume-BitLocker also call) and the startup PIN in clear text to Invoke-CimMethod
# (Add-BitLockerKeyProtector, Enable-BitLocker). PowerShell module logging (event 4103), which this profile enables for
# every module (PowerShell_ModuleLoggingNames), records the parameters of the commands it runs, so both secrets would reach
# the PowerShell event log. This policy calls the WMI class Win32_EncryptableVolume through the .NET methods of
# Microsoft.Management.Infrastructure instead: a .NET method call is not a command, so module logging never sees its
# arguments. The recovery password and the PIN in clear text are never passed as a parameter to a command (the PIN
# travels as a SecureString), and the password is written only with .NET methods. The manual actions suggest manage-bde,
# a program, for the same reason.
# Related FVE policies of the profile (documented in the README): RDVDenyWriteAccess = 1 makes removable drives
# read-only until they are encrypted; EnableBDEWithNoTPM decides whether BitLocker may be used without a TPM (this
# policy always requires a TPM, because the guide requires a TPM+PIN protector).
# Restore never decrypts the volume: it only reports how to do it, if the backup shows that the volume was not
# encrypted before the profile was applied.
# NOT validated on a real machine: ProtectKeyWithNumericalPassword and ProtectKeyWithTPMAndPIN followed by
# EncryptAfterHardwareTest on a decrypted volume, and the state Win32_EncryptableVolume reports while the hardware test
# that precedes the encryption is pending (FullyDecrypted with a TpmPin protector is assumed).

[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name                     = 'BitLocker_OSVolume'
  Description              = 'BitLocker: cifrado de la unidad del sistema con XTS-AES 256 y PIN de arranque'
  Type                     = 'Custom'
  EnsMeasure               = 'mp.si.2'
  Reference                = 'CCN-STIC-599AB25 7.6.2'
  Source                   = 'Guía'
  # The encryption starts after a restart, once the TPM and the PIN have passed the hardware test
  RequiresRestart          = $true
  # Encryption method of the guide (EncryptionMethodWithXtsOs = 7)
  ExpectedEncryptionMethod = 'XtsAes256'
  # Startup PIN of the guide (UseTPMPIN = 1, MinimumPIN = 8, UseEnhancedPin = 1). A larger MinimumPIN in the FVE
  # policies of the computer wins; 20 is the longest PIN BitLocker accepts
  MinimumPinLength         = 8
  MaximumPinLength         = 20
  IsValid                  = $null
  CurrentValue             = $null
  # Compliant, NotEncrypted, PendingActivation, InProgress, Decrypting, OtherMethod, ProtectionOff, MissingPin or
  # Unavailable (Get-BitLockerComplianceState)
  State                    = $null
  MountPoint               = $null
  VolumeStatus             = $null
  ProtectionStatus         = $null
  EncryptionMethod         = $null
  EncryptionPercentage     = $null
  ProtectorTypes           = @()
  ReadError                = $null
  # File where Set saved the recovery password (its path, never its content)
  RecoveryFile             = $null
  # Why Set did not encrypt the volume in this execution (cancelled, no valid PIN or folder, error...). Initialize-Policy
  # keeps it, so that the Assert action reports it as a manual action instead of asking the operator again
  SetOutcomeReason         = $null
  # Set already went through the encryption steps in this execution: it never asks the operator twice
  SetAttempted             = $false
  RequiresManualAction     = $false
  ManualActionOnly         = $false
  ManualActionReason       = $null
  # Shown by the engine before the policy is applied
  SetNotice                = $null
}

# Mount point of the operating system volume (for example, C:)
function Get-BitLockerOsMountPoint {
  return "$env:SystemDrive"
}

# WMI namespace of the class Win32_EncryptableVolume
function Get-BitLockerCimNamespace {
  return 'root\cimv2\Security\MicrosoftVolumeEncryption'
}

# Opens a CIM session on the local computer (Microsoft.Management.Infrastructure, as Get-CimInstance does)
function New-BitLockerCimSession {
  if (-not ('Microsoft.Management.Infrastructure.CimSession' -as [type])) {
    Add-Type -AssemblyName 'Microsoft.Management.Infrastructure, Version=1.0.0.0, Culture=neutral, PublicKeyToken=31bf3856ad364e35' -ErrorAction Stop
  }
  return [Microsoft.Management.Infrastructure.CimSession]::Create($null)
}

# Win32_EncryptableVolume instance of a volume (for example C:). Throws if it does not exist or cannot be read (the class
# needs an elevated execution)
function Get-BitLockerCimVolume {
  param(
    [Parameter(Mandatory = $true)]
    $Session,
    [Parameter(Mandatory = $true)]
    [string]$MountPoint
  )
  $letter = $MountPoint.TrimEnd('\')
  if ($letter -notmatch '\A[A-Za-z]:\z') { throw "La unidad '$MountPoint' no es válida." }
  $query = "SELECT * FROM Win32_EncryptableVolume WHERE DriveLetter = '$letter'"
  foreach ($instance in $Session.QueryInstances((Get-BitLockerCimNamespace), 'WQL', $query)) {
    if ($null -ne $instance) { return $instance }
  }
  throw "No se ha encontrado el volumen $MountPoint."
}

# Return code of a method of Win32_EncryptableVolume (0 = success)
function Get-BitLockerCimReturnCode {
  param(
    [Parameter(Mandatory = $true)]
    $ReturnValue
  )
  $code = $ReturnValue.Value
  if ($null -eq $code) { return [uint32]0xFFFFFFFF }
  return [uint32]$code
}

# Calls a method of Win32_EncryptableVolume whose arguments are not secret and returns its output parameters as a
# hashtable. Throws if the method does not return 0. Never used for the PIN nor for reading a recovery password
function Invoke-BitLockerCimMethod {
  param(
    [Parameter(Mandatory = $true)]
    $Session,
    [Parameter(Mandatory = $true)]
    $Volume,
    [Parameter(Mandatory = $true)]
    [string]$MethodName,
    [Parameter()]
    [hashtable]$Arguments = @{}
  )
  $parameters = [Microsoft.Management.Infrastructure.CimMethodParametersCollection]::new()
  foreach ($name in @($Arguments.Keys)) {
    $parameters.Add([Microsoft.Management.Infrastructure.CimMethodParameter]::Create([string]$name, $Arguments[$name], [Microsoft.Management.Infrastructure.CimFlags]::In))
  }
  $result = $Session.InvokeMethod((Get-BitLockerCimNamespace), $Volume, $MethodName, $parameters)
  $code = Get-BitLockerCimReturnCode -ReturnValue $result.ReturnValue
  if ($code -ne 0) { throw ('El método {0} de BitLocker ha devuelto el código 0x{1:X8}.' -f $MethodName, $code) }
  $output = @{}
  foreach ($parameter in $result.OutParameters) {
    if ($null -ne $parameter) { $output["$($parameter.Name)"] = $parameter.Value }
  }
  return $output
}

# Name that Get-BitLockerVolume uses for a code of Win32_EncryptableVolume (-Kind ConversionStatus, ProtectionStatus,
# EncryptionMethod or KeyProtectorType), or the code itself when it is not known
function ConvertFrom-BitLockerCimCode {
  param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('ConversionStatus', 'ProtectionStatus', 'EncryptionMethod', 'KeyProtectorType')]
    [string]$Kind,
    [Parameter()]
    [AllowNull()]
    $Code
  )
  $names = switch ($Kind) {
    'ConversionStatus' { @('FullyDecrypted', 'FullyEncrypted', 'EncryptionInProgress', 'DecryptionInProgress', 'EncryptionPaused', 'DecryptionPaused') }
    'ProtectionStatus' { @('Off', 'On', 'Unknown') }
    'EncryptionMethod' { @('None', 'Aes128Diffuser', 'Aes256Diffuser', 'Aes128', 'Aes256', 'Hardware', 'XtsAes128', 'XtsAes256') }
    'KeyProtectorType' { @('Unknown', 'Tpm', 'ExternalKey', 'RecoveryPassword', 'TpmPin', 'TpmStartupKey', 'TpmPinStartupKey', 'PublicKey', 'Password', 'TpmNetworkKey', 'AdAccountOrGroup') }
  }
  if ($null -eq $Code -or "$Code" -notmatch '\A\d+\z') { return 'Unknown' }
  $index = [int64]"$Code"
  if ($index -lt $names.Count) { return $names[$index] }
  return "$Code"
}

# Reads a volume through WMI and returns { VolumeStatus; ProtectionStatus; EncryptionMethod; EncryptionPercentage;
# KeyProtector }, with the names Get-BitLockerVolume uses and only the identifier and the type of each protector (never
# a recovery password). Throws if the volume cannot be read
function Get-BitLockerVolumeInfo {
  param(
    [Parameter(Mandatory = $true)]
    [string]$MountPoint
  )
  $session = New-BitLockerCimSession
  try {
    $volume = Get-BitLockerCimVolume -Session $session -MountPoint $MountPoint
    $conversion = Invoke-BitLockerCimMethod -Session $session -Volume $volume -MethodName 'GetConversionStatus'
    $protection = Invoke-BitLockerCimMethod -Session $session -Volume $volume -MethodName 'GetProtectionStatus'
    $method = Invoke-BitLockerCimMethod -Session $session -Volume $volume -MethodName 'GetEncryptionMethod'
    $list = Invoke-BitLockerCimMethod -Session $session -Volume $volume -MethodName 'GetKeyProtectors' -Arguments @{ KeyProtectorType = [uint32]0 }
    $protectors = New-Object System.Collections.Generic.List[object]
    foreach ($id in @($list['VolumeKeyProtectorID'])) {
      if (-not "$id") { continue }
      $type = Invoke-BitLockerCimMethod -Session $session -Volume $volume -MethodName 'GetKeyProtectorType' -Arguments @{ VolumeKeyProtectorID = "$id" }
      $protectors.Add([PSCustomObject]@{ KeyProtectorId = "$id"; KeyProtectorType = (ConvertFrom-BitLockerCimCode -Kind 'KeyProtectorType' -Code $type['KeyProtectorType']) })
    }
    return [PSCustomObject]@{
      VolumeStatus         = (ConvertFrom-BitLockerCimCode -Kind 'ConversionStatus' -Code $conversion['ConversionStatus'])
      ProtectionStatus     = (ConvertFrom-BitLockerCimCode -Kind 'ProtectionStatus' -Code $protection['ProtectionStatus'])
      EncryptionMethod     = (ConvertFrom-BitLockerCimCode -Kind 'EncryptionMethod' -Code $method['EncryptionMethod'])
      EncryptionPercentage = $conversion['EncryptionPercentage']
      KeyProtector         = $protectors.ToArray()
    }
  }
  finally {
    $session.Dispose()
  }
}

# Reads the operating system volume and returns only what the policy needs: VolumeStatus, ProtectionStatus,
# EncryptionMethod, EncryptionPercentage and the types of its protectors. Throws if the volume cannot be read
function Get-BitLockerOsVolumeState {
  param(
    [Parameter(Mandatory = $true)]
    [string]$MountPoint
  )
  $volume = Get-BitLockerVolumeInfo -MountPoint $MountPoint
  if ($null -eq $volume) { throw "No se ha encontrado el volumen $MountPoint." }
  $types = New-Object System.Collections.Generic.List[string]
  foreach ($protector in $volume.KeyProtector) {
    if ($null -ne $protector) { $types.Add("$($protector.KeyProtectorType)") }
  }
  # An integer for WMI, a real number (for example 47.3) for other sources: only its integer part is kept
  $percentage = $null
  $rawPercentage = $volume.EncryptionPercentage
  if ($null -ne $rawPercentage -and "$rawPercentage" -match '\A\s*\d+([.,]\d+)?\s*\z') {
    $percentage = [int][math]::Floor([double]("$rawPercentage".Trim().Replace(',', '.')))
  }
  return [PSCustomObject]@{
    VolumeStatus         = "$($volume.VolumeStatus)"
    ProtectionStatus     = "$($volume.ProtectionStatus)"
    EncryptionMethod     = "$($volume.EncryptionMethod)"
    EncryptionPercentage = $percentage
    ProtectorTypes       = $types.ToArray()
  }
}

# Returns { Present; Ready; Error } for the TPM of the computer. It never throws
function Get-BitLockerTpmState {
  if (-not (Get-Command -Name Get-Tpm -ErrorAction SilentlyContinue)) {
    return [PSCustomObject]@{ Present = $false; Ready = $false; Error = 'el módulo TrustedPlatformModule no está disponible' }
  }
  try {
    $tpm = Get-Tpm -ErrorAction Stop
    return [PSCustomObject]@{ Present = [bool]$tpm.TpmPresent; Ready = [bool]$tpm.TpmReady; Error = $null }
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    return [PSCustomObject]@{ Present = $false; Ready = $false; Error = "$_" }
  }
}

# Value of the BitLocker group policies (HKLM\SOFTWARE\Policies\Microsoft\FVE), or $null when it is not defined
function Get-BitLockerFvePolicyValue {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Name
  )
  $path = 'HKLM:\SOFTWARE\Policies\Microsoft\FVE'
  if (-not (Test-Path -LiteralPath $path)) { return $null }
  $item = Get-ItemProperty -LiteralPath $path -ErrorAction Stop
  return (Get-PropertyValue $item $Name)
}

# What the FVE policies allow for the startup PIN: { Allowed (a TPM+PIN protector can be created: UseAdvancedStartup = 1
# and UseTPMPIN = 1 or 2); EnhancedPin (letters and symbols allowed: UseEnhancedPin = 1); MinimumLength }
function Get-BitLockerPinPolicy {
  $advanced = ConvertTo-PolicyNumber (Get-BitLockerFvePolicyValue -Name 'UseAdvancedStartup')
  $tpmPin = ConvertTo-PolicyNumber (Get-BitLockerFvePolicyValue -Name 'UseTPMPIN')
  $enhanced = ConvertTo-PolicyNumber (Get-BitLockerFvePolicyValue -Name 'UseEnhancedPin')
  $minimum = ConvertTo-PolicyNumber (Get-BitLockerFvePolicyValue -Name 'MinimumPIN')
  $length = [int]$PolicyMeta.MinimumPinLength
  if ($null -ne $minimum -and $minimum -gt $length -and $minimum -le $PolicyMeta.MaximumPinLength) { $length = [int]$minimum }
  return [PSCustomObject]@{
    Allowed       = ($advanced -eq 1 -and ($tpmPin -eq 1 -or $tpmPin -eq 2))
    EnhancedPin   = ($enhanced -eq 1)
    MinimumLength = $length
  }
}

# True if the PowerShell transcription may copy what is shown on screen to a file, so the recovery password is not
# shown: a group policy, the PowerShell 7 configuration file (powershell.config.json) or a transcript already started in
# this session (Start-Transcript)
function Test-BitLockerTranscriptionEnabled {
  foreach ($root in @('HKLM:', 'HKCU:')) {
    foreach ($subKey in @('SOFTWARE\Policies\Microsoft\Windows\PowerShell\Transcription', 'SOFTWARE\Policies\Microsoft\PowerShellCore\Transcription')) {
      $path = "$root\$subKey"
      if (-not (Test-Path -LiteralPath $path)) { continue }
      $item = Get-ItemProperty -LiteralPath $path -ErrorAction SilentlyContinue
      if ("$(Get-PropertyValue $item 'EnableTranscripting')" -eq '1') { return $true }
    }
  }
  if ($PSVersionTable.PSEdition -eq 'Core') {
    $configFiles = @(
      (Join-Path $PSHOME 'powershell.config.json'),
      (Join-Path ([System.Environment]::GetFolderPath('MyDocuments')) 'PowerShell\powershell.config.json')
    )
    foreach ($configFile in $configFiles) {
      if (-not (Test-Path -LiteralPath $configFile -PathType Leaf)) { continue }
      try {
        $settings = [System.IO.File]::ReadAllText($configFile) | ConvertFrom-Json -ErrorAction Stop
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        # A file that cannot be read may enable it
        return $true
      }
      $transcription = Get-PropertyValue (Get-PropertyValue $settings 'PowerShellPolicies') 'Transcription'
      if ("$(Get-PropertyValue $transcription 'EnableTranscripting')" -eq 'True') { return $true }
    }
  }
  return (Test-BitLockerTranscriptRunning)
}

# True if a transcript started with Start-Transcript is running in this session. PowerShell has no public way to know
# it, so the internal list of the host is read; if it cannot be read, a running transcript is assumed
function Test-BitLockerTranscriptRunning {
  try {
    $flags = [System.Reflection.BindingFlags]'NonPublic,Public,Instance'
    $data = [System.Management.Automation.Host.PSHostUserInterface].GetProperty('TranscriptionData', $flags).GetValue($Host.UI)
    $transcripts = $data.GetType().GetProperty('Transcripts', $flags).GetValue($data)
    return ($transcripts.Count -gt 0)
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    return $true
  }
}

# True when this execution may encrypt the volume: an interactive execution that applies the profile, not a simulation
function Test-BitLockerSetAllowed {
  return ([bool](Get-PropertyValue $script:Info 'Interactive') -and -not [bool](Get-PropertyValue $script:Info 'WhatIf'))
}

# Asks a yes/no question. True only for an answer that starts with S (or Y)
function Read-BitLockerConfirmation {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Prompt
  )
  $answer = "$(Read-Host -Prompt $Prompt)"
  return ($answer -match '\A\s*[sSyY]')
}

# Asks for the startup PIN twice, without echo. Returns it as a SecureString, or $null when the operator leaves it
# empty or after three failed attempts. Its text is only kept in local variables while it is checked: it is never
# passed to a command nor shown
function Read-BitLockerStartupPin {
  param(
    [Parameter(Mandatory = $true)]
    [int]$MinimumLength,
    [Parameter(Mandatory = $true)]
    [int]$MaximumLength,
    [Parameter(Mandatory = $true)]
    [bool]$EnhancedPin
  )
  $rule = if ($EnhancedPin) { 'letras, números, espacios y símbolos' } else { 'solo números' }
  for ($attempt = 1; $attempt -le 3; $attempt++) {
    $first = Read-Host -Prompt "PIN de arranque de BitLocker ($MinimumLength a $MaximumLength caracteres, $rule; Enter para cancelar)" -AsSecureString
    if ($null -eq $first -or $first.Length -eq 0) { return $null }
    $second = Read-Host -Prompt 'Repite el PIN de arranque' -AsSecureString
    if ($null -eq $second) { return $null }
    $firstText = [System.Net.NetworkCredential]::new('', $first).Password
    $secondText = [System.Net.NetworkCredential]::new('', $second).Password
    try {
      $problem = $null
      if ($firstText -cne $secondText) { $problem = 'los dos PIN no coinciden' }
      elseif ($firstText.Length -lt $MinimumLength -or $firstText.Length -gt $MaximumLength) { $problem = "debe tener entre $MinimumLength y $MaximumLength caracteres" }
      elseif (-not $EnhancedPin -and -not [regex]::IsMatch($firstText, '\A[0-9]+\z')) { $problem = 'las directivas de BitLocker de este equipo solo admiten números (UseEnhancedPin no está activado)' }
      elseif (-not [regex]::IsMatch($firstText, '\A[\x20-\x7E]+\z')) { $problem = 'solo se admiten letras sin tilde, números, espacios y símbolos del teclado inglés (el PIN se escribe antes de cargar Windows)' }
      $second.Dispose()
      if (-not $problem) { return $first }
      $first.Dispose()
      Show-Warning "PIN de arranque no válido: $problem."
    }
    finally {
      $firstText = $null
      $secondText = $null
    }
  }
  return $null
}

# Returns why a folder cannot hold the recovery password, or $null when it can. It must be an absolute path to a folder
# that exists, outside the folder of the tool (Logs, Backups and Temp included) and the temporary folders
function Get-BitLockerRecoveryFolderProblem {
  param(
    [Parameter()]
    [AllowNull()]
    [AllowEmptyString()]
    [string]$Path
  )
  $text = "$Path".Trim().Trim('"').Trim()
  if (-not $text) { return 'No se ha indicado ninguna carpeta.' }
  if ($text -notmatch '\A([A-Za-z]:\\|\\\\[^\\]+\\[^\\]+)') { return "La ruta '$text' no es una ruta absoluta (por ejemplo, E:\Recuperacion o \\servidor\recurso\carpeta)." }
  try {
    $full = [System.IO.Path]::GetFullPath($text)
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    return "La ruta '$text' no es válida."
  }
  $comparable = $full.TrimEnd('\')
  $forbidden = @(
    (Get-WinEnsRoot)
    (Get-PropertyValue $script:Paths 'LogsFolder')
    (Get-PropertyValue $script:Paths 'BackupsFolder')
    $script:TempFolder
    [System.IO.Path]::GetTempPath()
    $env:TEMP
  )
  foreach ($root in $forbidden) {
    if (-not "$root".Trim()) { continue }
    try { $rootFull = [System.IO.Path]::GetFullPath("$root").TrimEnd('\') } catch { if (Test-WinEnsExit $_) { throw }; continue }
    if ($comparable -ieq $rootFull -or $comparable.StartsWith("$rootFull\", [System.StringComparison]::OrdinalIgnoreCase)) {
      return "La carpeta '$full' está dentro de '$rootFull' (carpeta de la herramienta, de sus registros, copias o archivos temporales, o carpeta temporal de Windows). Elige otra, por ejemplo una unidad USB."
    }
  }
  if (-not (Test-Path -LiteralPath $full -PathType Container)) { return "La carpeta '$full' no existe." }
  return $null
}

# Asks for the folder where the recovery password will be saved. The configuration key BitLockerRecoveryFolder is
# proposed as the default answer (it is never used without asking). Returns the full path, or $null when the operator
# cancels or after three invalid answers
function Read-BitLockerRecoveryFolder {
  param(
    [Parameter(Mandatory = $true)]
    [string]$MountPoint
  )
  $default = "$(Get-PropertyValue $script:Config 'BitLockerRecoveryFolder')".Trim()
  for ($attempt = 1; $attempt -le 3; $attempt++) {
    $prompt = if ($default) {
      "Carpeta donde guardar la contraseña de recuperación (Enter para usar '$default'; N para cancelar)"
    }
    else {
      'Carpeta donde guardar la contraseña de recuperación, mejor fuera de este equipo (por ejemplo, una unidad USB; Enter para cancelar)'
    }
    $answer = "$(Read-Host -Prompt $prompt)".Trim()
    if (-not $answer) {
      if (-not $default) { return $null }
      $answer = $default
    }
    elseif ($default -and $answer -match '\A[nN]\z') {
      return $null
    }
    $problem = Get-BitLockerRecoveryFolderProblem -Path $answer
    if ($problem) {
      Show-Warning $problem
      continue
    }
    $full = [System.IO.Path]::GetFullPath($answer.Trim('"'))
    if ("$([System.IO.Path]::GetPathRoot($full))".TrimEnd('\') -ieq $MountPoint.TrimEnd('\')) {
      Show-Warning "La carpeta '$full' está en la unidad que se va a cifrar: si el equipo no arranca, no podrás leer la contraseña de recuperación."
      if (-not (Read-BitLockerConfirmation -Prompt '¿Guardarla ahí de todos modos? (S/N)')) { continue }
    }
    return $full
  }
  return $null
}

# Host interface where the recovery password is shown. The password is written with its WriteLine method, never with a
# command (Write-Host would hand it to module logging)
function Get-BitLockerHostUI {
  return $Host.UI
}

# Adds a recovery password protector to the volume (Windows generates the password) and returns its identifier
function Add-BitLockerRecoveryProtector {
  param(
    [Parameter(Mandatory = $true)]
    [string]$MountPoint
  )
  $session = New-BitLockerCimSession
  try {
    $volume = Get-BitLockerCimVolume -Session $session -MountPoint $MountPoint
    $output = Invoke-BitLockerCimMethod -Session $session -Volume $volume -MethodName 'ProtectKeyWithNumericalPassword'
    $id = "$($output['VolumeKeyProtectorID'])"
    if (-not $id) { throw "Windows no ha devuelto el identificador del protector de recuperación creado en $MountPoint." }
    return $id
  }
  finally {
    $session.Dispose()
  }
}

# Recovery password of a protector of the volume. It is read with a .NET call (never with a command) and returned to the
# caller, which only writes it with .NET methods
function Get-BitLockerRecoveryPassword {
  param(
    [Parameter(Mandatory = $true)]
    [string]$MountPoint,
    [Parameter(Mandatory = $true)]
    [string]$ProtectorId
  )
  $session = New-BitLockerCimSession
  try {
    $volume = Get-BitLockerCimVolume -Session $session -MountPoint $MountPoint
    $parameters = [Microsoft.Management.Infrastructure.CimMethodParametersCollection]::new()
    $parameters.Add([Microsoft.Management.Infrastructure.CimMethodParameter]::Create('VolumeKeyProtectorID', $ProtectorId, [Microsoft.Management.Infrastructure.CimFlags]::In))
    $result = $session.InvokeMethod((Get-BitLockerCimNamespace), $volume, 'GetKeyProtectorNumericalPassword', $parameters)
    $code = Get-BitLockerCimReturnCode -ReturnValue $result.ReturnValue
    if ($code -ne 0) { throw ('El método GetKeyProtectorNumericalPassword de BitLocker ha devuelto el código 0x{0:X8}.' -f $code) }
    $password = $null
    foreach ($parameter in $result.OutParameters) {
      if ($null -ne $parameter -and "$($parameter.Name)" -eq 'NumericalPassword') { $password = "$($parameter.Value)" }
    }
    $result = $null
    if (-not $password) { throw "Windows no ha devuelto la contraseña de recuperación del protector $ProtectorId." }
    return $password
  }
  finally {
    $session.Dispose()
  }
}

# Removes a protector of the volume (used to undo the protectors added by Set when the encryption cannot be enabled)
function Remove-BitLockerProtector {
  param(
    [Parameter(Mandatory = $true)]
    [string]$MountPoint,
    [Parameter(Mandatory = $true)]
    [string]$ProtectorId
  )
  $session = New-BitLockerCimSession
  try {
    $volume = Get-BitLockerCimVolume -Session $session -MountPoint $MountPoint
    $null = Invoke-BitLockerCimMethod -Session $session -Volume $volume -MethodName 'DeleteKeyProtector' -Arguments @{ VolumeKeyProtectorID = $ProtectorId }
  }
  finally {
    $session.Dispose()
  }
}

# True if the file system of a path keeps permissions (NTFS, ReFS). A network path, or one whose file system cannot be
# read, is assumed to keep them
function Test-BitLockerAclFileSystem {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path
  )
  try {
    $root = [System.IO.Path]::GetPathRoot($Path)
    if (-not $root -or $root.StartsWith('\\')) { return $true }
    $format = (New-Object System.IO.DriveInfo -ArgumentList $root).DriveFormat
    return ($format -eq 'NTFS' -or $format -eq 'ReFS')
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    return $true
  }
}

# Creates the recovery password file and returns its stream. It never overwrites a file (CreateNew). On a file system
# with permissions, the file is born with a protected DACL: full control for SYSTEM, Administrators and the operator,
# nothing inherited from the folder, so no other user of the computer can read it. FAT and exFAT keep no permissions
function New-BitLockerRecoveryFile {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path
  )
  $rights = [System.Security.AccessControl.FileSystemRights]::Write
  if (-not (Test-BitLockerAclFileSystem -Path $Path)) {
    return [System.IO.File]::Open($Path, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
  }
  $security = New-Object System.Security.AccessControl.FileSecurity
  $security.SetAccessRuleProtection($true, $false)
  $sids = @('S-1-5-18', 'S-1-5-32-544', [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value) | Select-Object -Unique
  foreach ($sid in $sids) {
    $identity = New-Object System.Security.Principal.SecurityIdentifier -ArgumentList $sid
    $rule = New-Object System.Security.AccessControl.FileSystemAccessRule -ArgumentList $identity, ([System.Security.AccessControl.FileSystemRights]::FullControl), ([System.Security.AccessControl.AccessControlType]::Allow)
    $security.AddAccessRule($rule)
  }
  if ($PSVersionTable.PSEdition -eq 'Core') {
    return [System.IO.FileSystemAclExtensions]::Create([System.IO.FileInfo]::new($Path), [System.IO.FileMode]::CreateNew, $rights, [System.IO.FileShare]::None, 4096, [System.IO.FileOptions]::None, $security)
  }
  return [System.IO.FileStream]::new($Path, [System.IO.FileMode]::CreateNew, $rights, [System.IO.FileShare]::None, 4096, [System.IO.FileOptions]::None, $security)
}

# Adds a recovery password protector to the volume, writes the recovery password to a new file in -Folder and, with
# -Display, shows it once on screen. Returns { Id; FilePath }, never the password. The password is only kept in a
# local variable of this function and written with .NET methods: it is never passed as a parameter to a command, nor to
# Show-Info/Show-Warning (log). If it cannot be read or the file cannot be written, the new protector is removed and it
# throws
function Save-BitLockerRecoveryProtector {
  param(
    [Parameter(Mandatory = $true)]
    [string]$MountPoint,
    [Parameter(Mandatory = $true)]
    [string]$Folder,
    [Parameter(Mandatory = $true)]
    [bool]$Display
  )
  $protectorId = Add-BitLockerRecoveryProtector -MountPoint $MountPoint
  try {
    $password = Get-BitLockerRecoveryPassword -MountPoint $MountPoint -ProtectorId $protectorId
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    $reason = $_.Exception.Message
    try {
      Remove-BitLockerProtector -MountPoint $MountPoint -ProtectorId $protectorId
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      Show-Warning "No se ha podido quitar el protector de recuperación $protectorId de ${MountPoint}: $($_.Exception.Message)"
    }
    throw "No se ha podido leer la contraseña de recuperación del protector $protectorId de ${MountPoint}: $reason. No se ha cifrado la unidad."
  }

  $fileName = 'BitLocker_{0}_{1}_{2}.txt' -f $env:COMPUTERNAME, $MountPoint.TrimEnd('\').TrimEnd(':'), $protectorId.Trim('{', '}')
  $filePath = [System.IO.Path]::Combine($Folder, $fileName)
  $stream = $null
  $writer = $null
  $fileCreated = $false
  try {
    $stream = New-BitLockerRecoveryFile -Path $filePath
    $fileCreated = $true
    $writer = [System.IO.StreamWriter]::new($stream, [System.Text.UTF8Encoding]::new($true))
    $writer.WriteLine('Contraseña de recuperación de BitLocker')
    $writer.WriteLine("Equipo: $env:COMPUTERNAME")
    $writer.WriteLine("Unidad: $MountPoint")
    $writer.WriteLine("Identificador del protector: $protectorId")
    $writer.WriteLine("Fecha: $((Get-Date).ToString('yyyy-MM-dd HH:mm:ss'))")
    $writer.WriteLine("Contraseña de recuperación: $password")
    $writer.WriteLine('Guarda este archivo fuera del equipo y en un lugar seguro: permite desbloquear la unidad sin el PIN.')
    $writer.Flush()
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    $reason = $_.Exception.Message
    if ($writer) { try { $writer.Dispose() } catch { Write-Verbose "No se ha podido cerrar el archivo: $($_.Exception.Message)" } }
    elseif ($stream) { try { $stream.Dispose() } catch { Write-Verbose "No se ha podido cerrar el archivo: $($_.Exception.Message)" } }
    $writer = $null
    $stream = $null
    $password = $null
    # A partial file would hold a password that no longer protects anything
    if ($fileCreated) {
      try { [System.IO.File]::Delete($filePath) } catch { Write-Verbose "No se ha podido eliminar el archivo incompleto: $($_.Exception.Message)" }
    }
    try {
      Remove-BitLockerProtector -MountPoint $MountPoint -ProtectorId $protectorId
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      Show-Warning "No se ha podido quitar el protector de recuperación $protectorId de ${MountPoint}: $($_.Exception.Message)"
    }
    # FVE_RdvDenyWriteAccess (MP_SI_2) leaves removable drives that are not encrypted with BitLocker read-only
    throw "No se ha podido guardar la contraseña de recuperación en '$filePath': $reason. No se ha cifrado la unidad. Si es una unidad extraíble sin cifrar, la política FVE_RdvDenyWriteAccess la deja en solo lectura: usa una unidad cifrada con BitLocker To Go o una carpeta de red."
  }
  finally {
    if ($writer) { $writer.Dispose() }
    elseif ($stream) { $stream.Dispose() }
  }

  if ($Display) {
    # Written to the host, never to the log
    $ui = Get-BitLockerHostUI
    $ui.WriteLine('')
    $ui.WriteLine("Contraseña de recuperación de BitLocker de $MountPoint (protector $protectorId):")
    $ui.WriteLine("    $password")
    $ui.WriteLine("Se ha guardado en '$filePath'. Guárdala en un lugar seguro: no se volverá a mostrar.")
    $ui.WriteLine('')
  }
  $password = $null
  return [PSCustomObject]@{ Id = $protectorId; FilePath = $filePath }
}

# Adds the TPM+PIN protector and asks Windows to encrypt the volume with XTS-AES 256 after the hardware test of the
# next restart (EncryptAfterHardwareTest; EncryptionFlags 1 = only the used space). The PIN is turned into text only for
# the .NET call that adds the protector. If the encryption cannot be scheduled, the new TPM+PIN protector is removed
function Enable-BitLockerOsVolume {
  param(
    [Parameter(Mandatory = $true)]
    [string]$MountPoint,
    [Parameter(Mandatory = $true)]
    [System.Security.SecureString]$Pin,
    [Parameter(Mandatory = $true)]
    [bool]$UsedSpaceOnly
  )
  $session = New-BitLockerCimSession
  try {
    $volume = Get-BitLockerCimVolume -Session $session -MountPoint $MountPoint
    $parameters = [Microsoft.Management.Infrastructure.CimMethodParametersCollection]::new()
    $parameters.Add([Microsoft.Management.Infrastructure.CimMethodParameter]::Create('PIN', [System.Net.NetworkCredential]::new('', $Pin).Password, [Microsoft.Management.Infrastructure.CimFlags]::In))
    $result = $session.InvokeMethod((Get-BitLockerCimNamespace), $volume, 'ProtectKeyWithTPMAndPIN', $parameters)
    $parameters = $null
    $code = Get-BitLockerCimReturnCode -ReturnValue $result.ReturnValue
    if ($code -ne 0) { throw ('El método ProtectKeyWithTPMAndPIN de BitLocker ha devuelto el código 0x{0:X8}.' -f $code) }
    $pinProtectorId = $null
    foreach ($parameter in $result.OutParameters) {
      if ($null -ne $parameter -and "$($parameter.Name)" -eq 'VolumeKeyProtectorID') { $pinProtectorId = "$($parameter.Value)" }
    }
    $flags = 0
    if ($UsedSpaceOnly) { $flags = 1 }
    try {
      $null = Invoke-BitLockerCimMethod -Session $session -Volume $volume -MethodName 'EncryptAfterHardwareTest' -Arguments @{ EncryptionMethod = [uint32]7; EncryptionFlags = [uint32]$flags }
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      $reason = $_.Exception.Message
      if ($pinProtectorId) {
        try {
          $null = Invoke-BitLockerCimMethod -Session $session -Volume $volume -MethodName 'DeleteKeyProtector' -Arguments @{ VolumeKeyProtectorID = $pinProtectorId }
        }
        catch {
          if (Test-WinEnsExit $_) { throw }
          Show-Warning "No se ha podido quitar el protector TPM+PIN $pinProtectorId de ${MountPoint}: $($_.Exception.Message)"
        }
      }
      throw $reason
    }
  }
  finally {
    $session.Dispose()
  }
}

# State of the volume against the guide (see State in $PolicyMeta)
function Get-BitLockerComplianceState {
  if ($PolicyMeta.ReadError) { return 'Unavailable' }
  $status = "$($PolicyMeta.VolumeStatus)"
  $method = "$($PolicyMeta.EncryptionMethod)"
  $hasPin = $false
  foreach ($type in @($PolicyMeta.ProtectorTypes)) {
    if ("$type" -in @('TpmPin', 'TpmPinStartupKey')) { $hasPin = $true }
  }
  $methodOk = ($method -eq $PolicyMeta.ExpectedEncryptionMethod)
  if ("$($PolicyMeta.ProtectionStatus)" -eq 'On' -and $methodOk -and $hasPin) { return 'Compliant' }
  if ($status -in @('DecryptionInProgress', 'DecryptionPaused')) { return 'Decrypting' }
  if ($status -ne 'FullyDecrypted' -and $method -and $method -notin @('None', 'Unknown') -and -not $methodOk) { return 'OtherMethod' }
  if ($status -eq 'FullyDecrypted') {
    if ($hasPin) { return 'PendingActivation' }
    return 'NotEncrypted'
  }
  if ($status -in @('EncryptionInProgress', 'EncryptionPaused')) { return 'InProgress' }
  if (-not $hasPin) { return 'MissingPin' }
  return 'ProtectionOff'
}

# Text of the current state for the reports
function Get-BitLockerCurrentText {
  if ($PolicyMeta.ReadError) { return "No se ha podido leer el estado de BitLocker: $($PolicyMeta.ReadError)" }
  $percentage = if ($null -ne $PolicyMeta.EncryptionPercentage) { " ($($PolicyMeta.EncryptionPercentage) %)" } else { '' }
  $status = switch ("$($PolicyMeta.VolumeStatus)") {
    'FullyDecrypted' { 'sin cifrar' }
    'FullyEncrypted' { 'cifrada' }
    'EncryptionInProgress' { "cifrando$percentage" }
    'EncryptionPaused' { "cifrado en pausa$percentage" }
    'DecryptionInProgress' { "descifrando$percentage" }
    'DecryptionPaused' { "descifrado en pausa$percentage" }
    Default { "$($PolicyMeta.VolumeStatus)" }
  }
  $protection = switch ("$($PolicyMeta.ProtectionStatus)") {
    'On' { 'activada' }
    'Off' { 'desactivada' }
    Default { "$($PolicyMeta.ProtectionStatus)" }
  }
  $types = @($PolicyMeta.ProtectorTypes)
  $protectors = if ($types.Count -gt 0) { $types -join ', ' } else { 'ninguno' }
  return "Unidad $($PolicyMeta.MountPoint): $status; protección $protection; método $($PolicyMeta.EncryptionMethod); protectores: $protectors"
}

function Initialize-Policy {
  $PolicyMeta.MountPoint = Get-BitLockerOsMountPoint
  $PolicyMeta.ReadError = $null
  try {
    $volume = Get-BitLockerOsVolumeState -MountPoint $PolicyMeta.MountPoint
    $PolicyMeta.VolumeStatus = $volume.VolumeStatus
    $PolicyMeta.ProtectionStatus = $volume.ProtectionStatus
    $PolicyMeta.EncryptionMethod = $volume.EncryptionMethod
    $PolicyMeta.EncryptionPercentage = $volume.EncryptionPercentage
    $PolicyMeta.ProtectorTypes = @($volume.ProtectorTypes)
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    $PolicyMeta.ReadError = "$_"
    $PolicyMeta.VolumeStatus = $null
    $PolicyMeta.ProtectionStatus = $null
    $PolicyMeta.EncryptionMethod = $null
    $PolicyMeta.EncryptionPercentage = $null
    $PolicyMeta.ProtectorTypes = @()
  }

  $PolicyMeta.State = Get-BitLockerComplianceState
  $PolicyMeta.IsValid = ($PolicyMeta.State -eq 'Compliant')
  $PolicyMeta.CurrentValue = Get-BitLockerCurrentText
  $PolicyMeta.SetNotice = $null

  $mountPoint = $PolicyMeta.MountPoint
  $fileText = if ($PolicyMeta.RecoveryFile) { " La contraseña de recuperación está en '$($PolicyMeta.RecoveryFile)': guárdala fuera del equipo." } else { '' }
  $reason = $null
  switch ($PolicyMeta.State) {
    'Compliant' { }
    'Unavailable' { $reason = "No se ha podido leer el estado de BitLocker de $mountPoint ($($PolicyMeta.ReadError)). Compruébalo con 'manage-bde -status $mountPoint'." }
    'Decrypting' { $reason = "La unidad $mountPoint se está descifrando. Cuando termine, vuelve a aplicar el perfil para cifrarla." }
    'OtherMethod' { $reason = "La unidad $mountPoint ya está cifrada con $($PolicyMeta.EncryptionMethod). Pasar a XTS-AES 256 exige descifrarla ('manage-bde -off $mountPoint') y volver a cifrarla; la herramienta no lo hace por sí sola." }
    'PendingActivation' { $reason = "BitLocker está preparado en ${mountPoint}: reinicia el equipo e introduce el PIN de arranque. El cifrado empezará tras la comprobación del TPM y seguirá en segundo plano.$fileText" }
    'InProgress' { $reason = "El cifrado de $mountPoint está en curso; vuelve a comprobarlo cuando termine. Si está en pausa, reanúdalo con 'manage-bde -resume $mountPoint'.$fileText" }
    'ProtectionOff' { $reason = "La protección de BitLocker de $mountPoint está suspendida: reanúdala con 'manage-bde -protectors -enable $mountPoint'." }
    'MissingPin' { $reason = "La unidad $mountPoint está cifrada pero sin PIN de arranque: añade un protector TPM+PIN con 'manage-bde -protectors -add $mountPoint -TPMAndPIN' (requiere las directivas FVE del grupo MP_SI_2)." }
    'NotEncrypted' {
      if ($PolicyMeta.SetOutcomeReason) {
        $reason = "$($PolicyMeta.SetOutcomeReason)"
      }
      elseif ($PolicyMeta.SetAttempted) {
        $reason = "Se ha activado BitLocker en $mountPoint en esta ejecución, pero la unidad todavía no muestra el protector TPM+PIN. Reinicia el equipo y compruébalo con 'manage-bde -status $mountPoint'.$fileText"
      }
      elseif ((Get-PropertyValue $script:Info 'Action') -ne 'Set') {
        $reason = "La unidad $mountPoint no está cifrada con BitLocker: aplica el perfil en una ejecución interactiva para cifrarla."
      }
      elseif (-not [bool](Get-PropertyValue $script:Info 'Interactive')) {
        $reason = "La unidad $mountPoint no está cifrada. BitLocker solo se activa en una ejecución interactiva, porque hay que indicar el PIN de arranque y dónde guardar la contraseña de recuperación: ejecuta la herramienta sin -Action y aplica el perfil."
      }
      elseif ([bool](Get-PropertyValue $script:Info 'WhatIf')) {
        $reason = "La unidad $mountPoint no está cifrada. Al aplicar el perfil de forma interactiva se pedirá confirmación, el PIN de arranque y la carpeta donde guardar la contraseña de recuperación."
      }
      else {
        $tpm = Get-BitLockerTpmState
        if (-not $tpm.Present -or -not $tpm.Ready) {
          $detail = if ($tpm.Error) { " ($($tpm.Error))" } else { '' }
          $reason = "No hay un TPM preparado en este equipo$detail y el PIN de arranque de BitLocker lo necesita. Actívalo en el firmware (UEFI) y vuelve a aplicar el perfil."
        }
        else {
          $PolicyMeta.SetNotice = "Se cifrará la unidad $mountPoint con BitLocker (XTS-AES 256) y un PIN de arranque. Se pedirá el PIN y una carpeta fuera de la herramienta (mejor una unidad USB) donde guardar la contraseña de recuperación. Después habrá que reiniciar e introducir el PIN en cada arranque."
        }
      }
    }
  }
  $PolicyMeta.RequiresManualAction = ($null -ne $reason)
  # Nothing can be changed automatically in any of these states: the policy is only reported as a manual action
  $PolicyMeta.ManualActionOnly = ($null -ne $reason)
  $PolicyMeta.ManualActionReason = $reason
}

function Test-Policy {
  $expected = "Protección activada, cifrado $($PolicyMeta.ExpectedEncryptionMethod) y protector TPM+PIN"
  Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $expected -CurrentValue $PolicyMeta.CurrentValue -ValidValue:$PolicyMeta.IsValid -PolicyMeta $PolicyMeta
}

function Backup-Policy {
  # Only the state of the volume: no protector identifier nor any secret. WasDecrypted tells Restore whether Set may
  # have enabled BitLocker
  $Backup[$PolicyInfo.Name] = [PSCustomObject]@{
    Format           = 'BitLocker'
    MountPoint       = $PolicyMeta.MountPoint
    VolumeStatus     = $PolicyMeta.VolumeStatus
    ProtectionStatus = $PolicyMeta.ProtectionStatus
    EncryptionMethod = $PolicyMeta.EncryptionMethod
    ProtectorTypes   = @($PolicyMeta.ProtectorTypes)
    WasDecrypted     = ($PolicyMeta.State -eq 'NotEncrypted')
  }
  Save-Backup -GroupName $GroupName -PolicyName $PolicyInfo.Name
}

# Records why this execution did not encrypt the volume and shows it
function Set-BitLockerOutcome {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Reason
  )
  $PolicyMeta.SetOutcomeReason = $Reason
  Show-Warning "[$($PolicyInfo.Name)] $Reason"
}

function Set-Policy {
  Initialize-Policy
  # Only a decrypted volume, in an interactive execution with a TPM, is encrypted (see Initialize-Policy)
  if ($PolicyMeta.SetAttempted -or $PolicyMeta.State -ne 'NotEncrypted' -or $PolicyMeta.ManualActionOnly -or -not (Test-BitLockerSetAllowed)) { return }

  # Reported if anything below stops: the Assert action must not ask the operator again in this execution
  $PolicyMeta.SetAttempted = $true
  $PolicyMeta.SetOutcomeReason = 'No se ha completado la activación de BitLocker en esta ejecución: revisa los errores del registro y vuelve a aplicar el perfil.'
  $mountPoint = $PolicyMeta.MountPoint
  $pinPolicy = Get-BitLockerPinPolicy
  if (-not $pinPolicy.Allowed) {
    Set-BitLockerOutcome "Las directivas de BitLocker de este equipo no permiten un PIN de arranque con TPM (hacen falta UseAdvancedStartup = 1 y UseTPMPIN = 1 o 2 en HKLM\SOFTWARE\Policies\Microsoft\FVE). Aplica antes las políticas FVE del grupo MP_SI_2 y vuelve a aplicar el perfil."
    return
  }
  if (-not (Read-BitLockerConfirmation -Prompt "¿Cifrar ahora la unidad $mountPoint con BitLocker (XTS-AES 256 y PIN de arranque)? (S/N)")) {
    Set-BitLockerOutcome "No se ha confirmado el cifrado de $mountPoint con BitLocker. Vuelve a aplicar el perfil de forma interactiva cuando quieras cifrarla."
    return
  }
  $pin = Read-BitLockerStartupPin -MinimumLength $pinPolicy.MinimumLength -MaximumLength ([int]$PolicyMeta.MaximumPinLength) -EnhancedPin $pinPolicy.EnhancedPin
  if ($null -eq $pin) {
    Set-BitLockerOutcome "No se ha indicado un PIN de arranque válido, por lo que no se ha cifrado $mountPoint."
    return
  }
  # If the execution stops (Ctrl+C, the window is closed, an error) after the recovery password protector is added and
  # before BitLocker is enabled, the finally block removes the protector and its file
  $saved = $null
  $enabled = $false
  $cleaned = $false
  try {
    $folder = Read-BitLockerRecoveryFolder -MountPoint $mountPoint
    if (-not $folder) {
      Set-BitLockerOutcome "No se ha indicado una carpeta válida para guardar la contraseña de recuperación, por lo que no se ha cifrado $mountPoint."
      return
    }
    $display = -not (Test-BitLockerTranscriptionEnabled)
    if (-not $display) {
      Show-Warning "[$($PolicyInfo.Name)] La transcripción de PowerShell está activada en este equipo: la contraseña de recuperación no se mostrará en pantalla, consúltala en el archivo."
    }
    $saved = Save-BitLockerRecoveryProtector -MountPoint $mountPoint -Folder $folder -Display $display
    $PolicyMeta.RecoveryFile = $saved.FilePath
    Show-Info -Message "[$($PolicyInfo.Name)] Contraseña de recuperación de $mountPoint guardada en '$($saved.FilePath)' (protector $($saved.Id))."

    $answer = "$(Read-Host -Prompt 'Comprueba el archivo y guarda la contraseña de recuperación en un lugar seguro. Pulsa Enter para activar BitLocker (N para cancelar)')"
    $cancelled = ($answer -match '\A\s*[nN]')
    $enableError = $null
    if (-not $cancelled) {
      try {
        Enable-BitLockerOsVolume -MountPoint $mountPoint -Pin $pin -UsedSpaceOnly ([bool](Get-PropertyValue $script:Config 'BitLockerUsedSpaceOnly'))
        $enabled = $true
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        $enableError = "$_"
      }
    }
    if ($cancelled -or $enableError) {
      # The recovery password protector would be left alone on a volume that is not encrypted: it is removed with its file
      try {
        Remove-BitLockerProtector -MountPoint $mountPoint -ProtectorId $saved.Id
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Show-Warning "[$($PolicyInfo.Name)] No se ha podido quitar el protector de recuperación $($saved.Id) de ${mountPoint}: $_"
      }
      try { [System.IO.File]::Delete($saved.FilePath) } catch { Show-Warning "[$($PolicyInfo.Name)] No se ha podido eliminar '$($saved.FilePath)': elimínalo, ya no sirve. $_" }
      $PolicyMeta.RecoveryFile = $null
      $cleaned = $true
      if ($cancelled) {
        Set-BitLockerOutcome "Se ha cancelado el cifrado de $mountPoint antes de activarlo; se han quitado el protector de recuperación creado y su archivo."
        return
      }
      throw "No se ha podido activar BitLocker en ${mountPoint}: $enableError. Se han quitado el protector de recuperación creado y su archivo."
    }
  }
  finally {
    if ($saved -and -not $enabled -and -not $cleaned) {
      # Nothing is shown here: while the execution stops, writing to the screen may throw
      try { Remove-BitLockerProtector -MountPoint $mountPoint -ProtectorId $saved.Id } catch { $null = $_ }
      try { [System.IO.File]::Delete($saved.FilePath) } catch { $null = $_ }
      $PolicyMeta.RecoveryFile = $null
    }
    $pin.Dispose()
  }
  $PolicyMeta.SetOutcomeReason = $null
  # The encryption starts after the restart: it is not a failure of the validation
  $PolicyMeta | Add-Member -NotePropertyName PendingReboot -NotePropertyValue $true -Force
}

# Manual action needed to undo what Set did, or $null. Set only acts on a decrypted volume: if the backup shows that the
# volume was decrypted and BitLocker is enabled now, the tool enabled it. The volume is never decrypted automatically
function Get-BitLockerRestoreReason {
  $entry = $Backup[$PolicyInfo.Name]
  $wasDecrypted = Get-PropertyValue $entry 'WasDecrypted'
  if ($wasDecrypted -isnot [bool]) { return 'La copia de respaldo no contiene valores válidos para esta política, por lo que no se restaurará.' }
  if (-not $wasDecrypted) { return $null }
  switch ($PolicyMeta.State) {
    'NotEncrypted' { return $null }
    'Decrypting' { return $null }
    'Unavailable' { return "No se ha podido comprobar BitLocker en $($PolicyMeta.MountPoint) ($($PolicyMeta.ReadError)); antes de aplicar el perfil la unidad no estaba cifrada." }
  }
  return "La unidad $($PolicyMeta.MountPoint) no estaba cifrada antes de aplicar el perfil. La herramienta no la descifra al restaurar (la dejaría sin protección y tarda horas). Para descifrar: manage-bde -off $($PolicyMeta.MountPoint)"
}

function Restore-Policy {
  Initialize-Policy
  if ($null -eq (Get-PropertyValue $Backup[$PolicyInfo.Name] 'WasDecrypted')) {
    throw "La copia de respaldo no contiene valores válidos para esta política."
  }
  $reason = Get-BitLockerRestoreReason
  if ($reason) {
    Show-Warning "[$($PolicyInfo.Name)] $reason"
    Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason $reason
  }
}

function Assert-Policy {
  switch ($script:Info.Action) {
    "Set" {
      Initialize-Policy
      return [bool]$PolicyMeta.IsValid
    }
    "Restore" {
      Initialize-Policy
      $reason = Get-BitLockerRestoreReason
      if ($reason) {
        # Nothing the tool can restore: reported as a manual action, never retried
        $PolicyMeta | Add-Member -NotePropertyName RestoreUnavailable -NotePropertyValue $true -Force
        $PolicyMeta | Add-Member -NotePropertyName RestoreUnavailableReason -NotePropertyValue $reason -Force
        return $false
      }
      return $true
    }
  }
  return $true
}
