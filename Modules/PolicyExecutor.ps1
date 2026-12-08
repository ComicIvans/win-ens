###############################################################################
# PolicyExecutor.ps1
# Functions to execute common policy types
###############################################################################

#region Helpers

# Compares two policy values. Lists (e.g. REG_MULTI_SZ) are compared element by element,
# instead of using -eq, which filters arrays instead of comparing them
function Test-PolicyValueEqual {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Current,
    [Parameter()]
    [AllowNull()]
    [object]$Expected
  )

  if ($null -eq $Current -and $null -eq $Expected) { return $true }
  if ($null -eq $Current -or $null -eq $Expected) { return $false }

  $currentIsList = $Current -is [System.Collections.IEnumerable] -and $Current -isnot [string]
  $expectedIsList = $Expected -is [System.Collections.IEnumerable] -and $Expected -isnot [string]
  if ($currentIsList -or $expectedIsList) {
    $currentItems = @($Current | ForEach-Object { "$_" })
    $expectedItems = @($Expected | ForEach-Object { "$_" })
    if ($currentItems.Count -ne $expectedItems.Count) { return $false }
    for ($i = 0; $i -lt $currentItems.Count; $i++) {
      if ($currentItems[$i] -ne $expectedItems[$i]) { return $false }
    }
    return $true
  }

  return [bool]($Current -eq $Expected)
}

# Converts a policy value to a 64-bit integer, or returns $null if it is not an integer
function ConvertTo-PolicyNumber {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )

  if ($null -eq $Value -or $Value -is [bool]) { return $null }
  if ($Value -is [System.Collections.IEnumerable] -and $Value -isnot [string]) { return $null }
  $text = "$Value".Trim()
  if ($text -notmatch '^-?\d+$') { return $null }
  return [long]$text
}

# Evaluates the numeric comparison methods (LessOrEqual / GreaterOrEqual), including the optional
# MinimumValue and MaximumValue bounds. Without a lower bound, values such as 0 or -1, which usually
# mean "disabled" (no lockout, passwords never expire, no inactivity limit...), would be accepted
function Test-PolicyNumericValue {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Current,
    [Parameter(Mandatory = $true)]
    [object]$Expected,
    [Parameter(Mandatory = $true)]
    [ValidateSet('LessOrEqual', 'GreaterOrEqual')]
    [string]$Method,
    [Parameter()]
    [AllowNull()]
    [object]$MinimumValue,
    [Parameter()]
    [AllowNull()]
    [object]$MaximumValue,
    [Parameter()]
    [switch]$EnforceExpectedValue
  )

  $currentNumber = ConvertTo-PolicyNumber $Current
  $expectedNumber = ConvertTo-PolicyNumber $Expected
  if ($null -eq $currentNumber -or $null -eq $expectedNumber) { return $false }

  if ($Method -eq 'LessOrEqual' -and $currentNumber -gt $expectedNumber) { return $false }
  if ($Method -eq 'GreaterOrEqual' -and $currentNumber -lt $expectedNumber) { return $false }

  $minimumNumber = ConvertTo-PolicyNumber $MinimumValue
  if ($null -ne $minimumNumber -and $currentNumber -lt $minimumNumber) { return $false }
  $maximumNumber = ConvertTo-PolicyNumber $MaximumValue
  if ($null -ne $maximumNumber -and $currentNumber -gt $maximumNumber) { return $false }

  if ($EnforceExpectedValue -and $currentNumber -ne $expectedNumber) { return $false }
  return $true
}

# Returns the folder for temporary files (created by Main.ps1 inside the tool's protected folder)
function Get-WinEnsTempFolder {
  $folder = if ($Global:TempFolder) { $Global:TempFolder } else { [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\Temp")) }
  if (-not (Test-Path -LiteralPath $folder)) {
    New-Item -Path $folder -ItemType Directory -Force | Out-Null
  }
  return $folder
}

# Returns a new, unpredictable temporary file path
function New-WinEnsTempFilePath {
  param(
    [Parameter()]
    [string]$Extension = '.tmp'
  )
  return Join-Path (Get-WinEnsTempFolder) ("{0}{1}" -f [guid]::NewGuid().ToString('N'), $Extension)
}

# Removes the files created for a temporary path (secedit may create companion files with the same base name)
function Remove-WinEnsTempFiles {
  param(
    [Parameter(Mandatory = $true)]
    [string[]]$Paths
  )
  foreach ($path in $Paths) {
    if (-not $path) { continue }
    $folder = Split-Path -Path $path -Parent
    $baseName = [System.IO.Path]::GetFileNameWithoutExtension($path)
    Get-ChildItem -LiteralPath $folder -Filter "$baseName.*" -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
  }
}

# Exports the current local security policy with secedit and returns its lines. Throws on failure
function Export-SecurityPolicyLines {
  $cfgPath = New-WinEnsTempFilePath -Extension '.inf'
  try {
    $output = & secedit.exe /export /cfg $cfgPath /quiet 2>&1
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $cfgPath)) {
      throw "secedit /export ha terminado con el código $LASTEXITCODE. $($output -join ' ')"
    }
    return , @(Get-Content -LiteralPath $cfgPath -ErrorAction Stop)
  }
  finally {
    Remove-WinEnsTempFiles -Paths $cfgPath
  }
}

# Returns the value of a property in exported security policy lines, converting integers. $null if not present
function Get-SecurityPolicyLineValue {
  param(
    [Parameter()]
    [AllowNull()]
    [string[]]$Lines,
    [Parameter(Mandatory = $true)]
    [string]$Property
  )

  $escapedProperty = [regex]::Escape($Property)
  $line = $Lines | Where-Object { $_ -match "^(?i)$escapedProperty\s*=" } | Select-Object -First 1
  if ($line -and $line -match "=\s*(.*)$") {
    $rawValue = $Matches[1].Trim()
    $number = ConvertTo-PolicyNumber $rawValue
    if ($null -ne $number) {
      if ($number -ge [int]::MinValue -and $number -le [int]::MaxValue) { return [int]$number }
      return $number
    }
    return $rawValue
  }
  return $null
}

# Checks that a property and its value can be written as a single line of a security template.
# Values come from policies or from backup files, so line breaks or section headers must be rejected:
# otherwise a manipulated backup could inject arbitrary settings into the template applied by secedit
function Test-SecurityTemplateEntry {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Property,
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )

  if ($Property -notmatch '^[A-Za-z0-9_][A-Za-z0-9_\\\.\- ]*$') { return $false }
  if ($null -eq $Value) { return $true }
  if ($Value -is [System.Collections.IDictionary] -or $Value -is [PSCustomObject]) { return $false }
  $text = if ($Value -is [System.Collections.IEnumerable] -and $Value -isnot [string]) { ($Value | ForEach-Object { "$_" }) -join ',' } else { "$Value" }
  return ($text.Length -le 8192 -and $text -notmatch '[\x00-\x1F\x7F\[\]]')
}

# Applies only the given settings of one area of the security policy, using a minimal template and a
# temporary database. Unlike re-applying the whole exported policy over %windir%\security\local.sdb, it
# does not touch any other setting and does not accumulate settings in a persistent database
function Invoke-SecurityTemplate {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Area,
    [Parameter(Mandatory = $true)]
    [System.Collections.IDictionary]$Settings
  )

  $seceditArea = switch ($Area) {
    'Privilege Rights' { 'USER_RIGHTS' }
    { $_ -in @('System Access', 'Event Audit', 'Registry Values', 'Kerberos Policy', 'System Log', 'Security Log', 'Application Log') } { 'SECURITYPOLICY' }
    default { throw "Área de la política de seguridad no soportada: '$Area'." }
  }

  $lines = New-Object System.Collections.Generic.List[string]
  $lines.Add('[Unicode]')
  $lines.Add('Unicode=yes')
  $lines.Add("[$Area]")
  foreach ($property in $Settings.Keys) {
    $value = $Settings[$property]
    if (-not (Test-SecurityTemplateEntry -Property $property -Value $value)) {
      throw "El valor para '$property' contiene caracteres no permitidos o tiene un formato no válido."
    }
    $text = if ($null -eq $value) { '' } elseif ($value -is [System.Collections.IEnumerable] -and $value -isnot [string]) { ($value | ForEach-Object { "$_" }) -join ',' } else { "$value" }
    $lines.Add(("{0} = {1}" -f $property, $text).TrimEnd())
  }
  $lines.Add('[Version]')
  $lines.Add('signature="$CHICAGO$"')
  $lines.Add('Revision=1')

  $cfgPath = New-WinEnsTempFilePath -Extension '.inf'
  $dbPath = New-WinEnsTempFilePath -Extension '.sdb'
  $logPath = New-WinEnsTempFilePath -Extension '.log'
  try {
    Set-Content -LiteralPath $cfgPath -Value $lines -Encoding Unicode -ErrorAction Stop
    $output = & secedit.exe /configure /db $dbPath /cfg $cfgPath /areas $seceditArea /log $logPath /quiet 2>&1
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0) {
      $detail = if (Test-Path -LiteralPath $logPath) { (Get-Content -LiteralPath $logPath -Tail 15 -ErrorAction SilentlyContinue) -join ' ' } else { $output -join ' ' }
      throw "secedit /configure ha terminado con el código $exitCode. $detail"
    }
  }
  finally {
    Remove-WinEnsTempFiles -Paths @($cfgPath, $dbPath, $logPath)
  }

  # The cached export is no longer up to date
  $Global:SecpolLines = $null
}

# Converts a service start type (name or number) to the number used in the registry 'Start' value.
# Returns $null if it is not a valid start type
function ConvertTo-ServiceStartValue {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )

  if ($null -eq $Value) { return $null }
  $number = ConvertTo-PolicyNumber $Value
  if ($null -ne $number) {
    if ($number -ge 0 -and $number -le 4) { return [int]$number }
    return $null
  }
  switch ("$Value") {
    'Boot' { return 0 }
    'System' { return 1 }
    'Automatic' { return 2 }
    'Manual' { return 3 }
    'Disabled' { return 4 }
  }
  return $null
}

# Checks that a value read from a backup file has the type expected by a registry policy
function Test-RegistryBackupValue {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value,
    [Parameter(Mandatory = $true)]
    [string]$ValueKind
  )

  if ($null -eq $Value) { return $true }
  switch ($ValueKind) {
    { $_ -in @('DWord', 'QWord') } { return ($null -ne (ConvertTo-PolicyNumber $Value)) }
    { $_ -in @('String', 'ExpandString') } { return ($Value -is [string] -or $null -ne (ConvertTo-PolicyNumber $Value)) }
    'MultiString' {
      if ($Value -is [string]) { return $true }
      if ($Value -is [System.Collections.IEnumerable]) {
        foreach ($item in $Value) { if ($item -isnot [string]) { return $false } }
        return $true
      }
      return $false
    }
    default { return $false }
  }
}

#endregion

# Counts a policy whose original value is being restored, so that a restore that changes nothing does not ask for a restart
function Register-AppliedChange {
  if ($null -eq $Global:Info) { return }
  if ($null -eq $Global:Info.PSObject.Properties['AppliedChanges']) {
    $Global:Info | Add-Member -NotePropertyName AppliedChanges -NotePropertyValue 0
  }
  $Global:Info.AppliedChanges++
}

# Records whether restoring the policy would change anything (action RestorePending). Policies that already have the
# value of the backup are not planned: they are neither copied before the restore nor restored
function Set-PolicyRestorePending {
  param(
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyInfo,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter(Mandatory = $true)]
    [bool]$Pending,
    # The value differs from the backup, but the backup does not hold a value that can be restored
    [Parameter()]
    [switch]$Unavailable,
    [Parameter()]
    [string]$Reason = 'La copia de respaldo no contiene un valor que se pueda restaurar, por lo que se mantiene el valor actual.'
  )
  if ($Unavailable) {
    Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason $Reason
  }
  # Part of the policy could not be checked or restored (for example, an account or a user profile that no longer
  # exists) and was already reported as a manual action: the policy does not have the value of the backup
  $reported = @($Global:Info.ManualActions | Where-Object { $_ -and $_.Group -eq $GroupName -and $_.Policy -eq $PolicyInfo.Name }).Count -gt 0
  $unrestorable = [bool]$Unavailable -or (-not $Pending -and $reported)
  $PolicyMeta | Add-Member -NotePropertyName RestorePending -NotePropertyValue ($Pending -and -not $Unavailable) -Force
  $PolicyMeta | Add-Member -NotePropertyName RestoreUnavailable -NotePropertyValue $unrestorable -Force
  if (-not $Pending -and -not $unrestorable) {
    Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política ya tiene el valor original. No se realizará ninguna acción."
  }
}

# True if the current value of a registry policy matches the value saved in the backup
function Test-RegistryRestoreMatch {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter()]
    [AllowNull()]
    [object]$BackupValue
  )
  if ($PolicyMeta.ComparisonMethod -eq "ExactSet") {
    # A missing value and an empty list are different: restoring removes the value that applying the profile created
    if ($null -eq $PolicyMeta.CurrentValue -or $null -eq $BackupValue) {
      return ($null -eq $PolicyMeta.CurrentValue -and $null -eq $BackupValue)
    }
    $currentSet = ConvertTo-RegistryNormalizedSet -Source $PolicyMeta.CurrentValue
    $expectedSet = ConvertTo-RegistryNormalizedSet -Source $BackupValue
    return (-not (Compare-Object -ReferenceObject $currentSet -DifferenceObject $expectedSet))
  }
  return (Test-PolicyValueEqual -Current $PolicyMeta.CurrentValue -Expected $BackupValue)
}

# Handles the execution of custom policies
function Invoke-CustomPolicy {
  # $Backup is read by the functions of the custom policy (Backup-Policy, Restore-Policy...), through dynamic scope
  [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', 'Backup')]
  param (
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyInfo,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter(Mandatory = $true)]
    [System.Collections.IDictionary]$Backup,
    [Parameter(Mandatory = $true)]
    [ValidateSet('Initialize', 'Test', 'Backup', 'Set', 'Restore', 'Assert', 'RestorePending')]
    [string]$Action
  )

  # Check if the required functions are defined
  $requiredFunctions = @(
    "Initialize-Policy",
    "Test-Policy",
    "Backup-Policy",
    "Set-Policy",
    "Restore-Policy",
    "Assert-Policy"
  )

  foreach ($function in $requiredFunctions) {
    if (-not (Get-Command -Name $function -ErrorAction SilentlyContinue)) {
      Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] La función '$function' no está definida en la política."
      return
    }
  }

  if (-not $PolicyMeta.Initialized -and $Action -ne "Initialize") {
    Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no ha sido inicializada, por lo que no se ejecutará la acción." -NoConsole
    return
  }

  # Perform the action
  switch ($Action) {
    "Initialize" {
      # Initialize the policy
      try {
        Initialize-Policy
      }
      catch {
        Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Error al inicializar la política: $_"
        return
      }

      $PolicyMeta.Initialized = $true
    }
    "Test" {
      try {
        Test-Policy
      }
      catch {
        Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Error al comprobar la política: $_"
        return
      }
    }
    "Backup" {
      Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Creando copia de respaldo..." -NoConsole
      try {
        Backup-Policy
      }
      catch {
        Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Error al crear la copia de respaldo: $_"
        return
      }
    }
    "Set" {
      if ($PolicyMeta.IsValid) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política ya cumplía con el perfil."
      }
      else {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Ajustando política..." -NoConsole
        try {
          Set-Policy
        }
        catch {
          Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Error al ajustar la política: $_"
          return
        }
        if ($PolicyMeta.RequiresManualAction) {
          # The tool cannot (or must not) adjust this policy by itself
          Show-Warning "[$GroupName] [$($PolicyInfo.Name)] Requiere una acción manual: $($PolicyMeta.ManualActionReason)"
          Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason "$($PolicyMeta.ManualActionReason)"
        }
        else {
          Show-Success "[$GroupName] [$($PolicyInfo.Name)] Política ajustada correctamente."
        }
      }
    }
    "Restore" {
      if (Assert-Policy) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política ya tenía el valor original. No se realizará ninguna acción."
      }
      else {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Restaurando copia de respaldo..." -NoConsole
        Register-AppliedChange
        try {
          Restore-Policy
        }
        catch {
          Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Error al restaurar la política: $_"
          return
        }
        Show-Success "[$GroupName] [$($PolicyInfo.Name)] Copia de respaldo restaurada correctamente."
      }
    }
    "RestorePending" {
      # Assert-Policy may set RestoreUnavailable when the backup holds no value that can be restored
      $PolicyMeta | Add-Member -NotePropertyName RestoreUnavailable -NotePropertyValue $false -Force
      $PolicyMeta | Add-Member -NotePropertyName RestoreUnavailableReason -NotePropertyValue $null -Force
      $pending = -not (Assert-Policy)
      $restoreArgs = @{ GroupName = $GroupName; PolicyInfo = $PolicyInfo; PolicyMeta = $PolicyMeta; Pending = $pending; Unavailable = [bool]$PolicyMeta.RestoreUnavailable }
      if ($PolicyMeta.RestoreUnavailableReason) { $restoreArgs.Reason = "$($PolicyMeta.RestoreUnavailableReason)" }
      Set-PolicyRestorePending @restoreArgs
    }
    "Assert" {
      if (-not (Assert-Policy)) {
        if ($Global:Info.Action -eq "Set" -and $PolicyMeta.RequiresManualAction) {
          # Retrying would not change anything: the policy is reported as pending at the end
          Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason "$($PolicyMeta.ManualActionReason)"
        }
        else {
          $Global:AnyPolicyNotValidated = $true
          switch ($Global:Info.Action) {
            "Set" {
              Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política se encuentra desajustada. Reintentando..."
              Set-Policy
            }
            "Restore" {
              Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no tiene el valor original. Reintentando..."
              Restore-Policy
            }
          }
        }
      }
    }
    Default {
      Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Acción '$($Action)' no soportada."
      return
    }
  }

  # Clean all required functions
  foreach ($function in $requiredFunctions) {
    Remove-Item Function:\$function -ErrorAction SilentlyContinue
  }
}


#region Registry comparison and per-user registry (HKCU) helpers

# Normalizes a comma-separated string or a list into a sorted set of unique, trimmed strings
function ConvertTo-RegistryNormalizedSet {
  param (
    [Parameter()]
    [AllowNull()]
    [object]$Source
  )

  if ($null -eq $Source) { return , @() }

  $items =
  if ($Source -is [string]) { $Source.Split(',', [System.StringSplitOptions]::RemoveEmptyEntries) }
  elseif ($Source -is [System.Array]) { $Source }
  else { @($Source) }

  $tokens = foreach ($v in $items) {
    $t = $v.ToString().Trim()
    if (-not $t) { continue }
    $t
  }

  return , (@(@($tokens) | Sort-Object -Unique))
}

# Evaluates a registry value against the comparison method of a registry policy. Throws if the policy is not well defined
function Test-RegistryPolicyCompliance {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )

  switch ($PolicyMeta.ComparisonMethod) {
    "AllowedValues" {
      if ($null -eq $PolicyMeta.AllowedValues) {
        throw "No se han definido valores permitidos para esta política."
      }
      if ($PolicyMeta.AllowedValues -contains $Value) {
        return [bool](-not $Global:Config.EnforceMinimumPolicyValues -or $Value -eq $PolicyMeta.ExpectedValue)
      }
      return $false
    }
    { $_ -in @("GreaterOrEqual", "LessOrEqual") } {
      return [bool](Test-PolicyNumericValue -Current $Value -Expected $PolicyMeta.ExpectedValue -Method $PolicyMeta.ComparisonMethod `
          -MinimumValue $PolicyMeta.MinimumValue -MaximumValue $PolicyMeta.MaximumValue -EnforceExpectedValue:([bool]$Global:Config.EnforceMinimumPolicyValues))
    }
    "ExactSet" {
      if ($null -eq $Value -or $null -eq $PolicyMeta.ExpectedValue) {
        return ($null -eq $Value -and $null -eq $PolicyMeta.ExpectedValue)
      }
      $currentSet = ConvertTo-RegistryNormalizedSet -Source $Value
      $expectedSet = ConvertTo-RegistryNormalizedSet -Source $PolicyMeta.ExpectedValue
      return (-not (Compare-Object -ReferenceObject $currentSet -DifferenceObject $expectedSet))
    }
    "NotEmpty" {
      return ($null -ne $Value -and $Value.ToString().Trim() -ne '')
    }
    Default {
      throw "Método de comparación '$($PolicyMeta.ComparisonMethod)' no soportado."
    }
  }
}

# True if a hive file exists, or if it cannot be checked because access is denied
function Test-UserHiveFile {
  param(
    [Parameter()]
    [AllowNull()]
    [string]$Path
  )
  if (-not $Path) { return $false }
  try {
    $null = [System.IO.File]::GetAttributes($Path)
    return $true
  }
  catch [System.UnauthorizedAccessException] {
    return $true
  }
  catch {
    return $false
  }
}

# Returns the user profiles whose registry receives the HKCU policies: every user profile (S-1-5-21-...) and the
# Default profile, which is the template copied to the users that sign in for the first time
function Get-UserRegistryTarget {
  $profileList = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList'
  $loaded = @([Microsoft.Win32.Registry]::Users.GetSubKeyNames())
  $targets = New-Object System.Collections.Generic.List[object]

  foreach ($key in @(Get-ChildItem -LiteralPath $profileList -ErrorAction Stop)) {
    $sid = $key.PSChildName
    if ($sid -notmatch '\AS-1-5-21-\d+-\d+-\d+-\d+\z') { continue }
    $imagePath = (Get-ItemProperty -LiteralPath $key.PSPath -Name ProfileImagePath -ErrorAction SilentlyContinue).ProfileImagePath
    $hivePath = if ($imagePath) { Join-Path ([Environment]::ExpandEnvironmentVariables("$imagePath")) 'NTUSER.DAT' } else { $null }
    $isLoaded = $loaded -contains $sid
    # Profile entries without a hive (deleted profiles) are ignored. A hive that cannot be accessed is kept: loading it
    # will fail and the profile will be reported as not compliant
    if (-not $isLoaded -and -not (Test-UserHiveFile -Path $hivePath)) { continue }
    $label = $sid
    try { $label = (New-Object System.Security.Principal.SecurityIdentifier $sid).Translate([System.Security.Principal.NTAccount]).Value } catch { $label = $sid }
    $targets.Add([PSCustomObject]@{ Id = $sid; Label = $label; Loaded = $isLoaded; HivePath = $hivePath })
  }

  $defaultPath = (Get-ItemProperty -LiteralPath $profileList -Name Default -ErrorAction SilentlyContinue).Default
  if ($defaultPath) {
    $defaultHive = Join-Path ([Environment]::ExpandEnvironmentVariables("$defaultPath")) 'NTUSER.DAT'
    if (Test-UserHiveFile -Path $defaultHive) {
      $targets.Add([PSCustomObject]@{ Id = 'Default'; Label = 'Perfil predeterminado (Default)'; Loaded = $false; HivePath = $defaultHive })
    }
  }
  return , $targets.ToArray()
}

# Unloads a hive mounted by the tool under HKEY_USERS. The .NET handles must be released first
function Dismount-UserHive {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Name
  )
  # reg.exe writes to stderr on failure: with 'Stop', Windows PowerShell would throw instead of retrying
  $ErrorActionPreference = 'Continue'
  for ($i = 0; $i -lt 5; $i++) {
    [GC]::Collect()
    [GC]::WaitForPendingFinalizers()
    $null = & reg.exe unload "HKU\$Name" 2>&1
    if ($LASTEXITCODE -eq 0) { return }
    Start-Sleep -Milliseconds 300
  }
  Show-Warning "No se ha podido descargar el registro montado en HKEY_USERS\$Name. Se intentará de nuevo en la próxima ejecución." -NoConsole
}

# Unloads the hives left mounted by a previous execution that was interrupted
function Clear-StaleUserHiveMount {
  foreach ($name in @([Microsoft.Win32.Registry]::Users.GetSubKeyNames() | Where-Object { $_ -like 'WINENS_*' })) {
    Dismount-UserHive -Name $name
  }
}

# Runs $ScriptBlock with the name of the subkey of HKEY_USERS where the hive of the target is available. A hive that
# is not loaded (user not signed in, Default profile) is loaded temporarily and always unloaded afterwards
function Invoke-WithUserHive {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$Target,
    [Parameter(Mandatory = $true)]
    [scriptblock]$ScriptBlock
  )

  if ($Target.Loaded) {
    return (& $ScriptBlock $Target.Id)
  }

  $mount = 'WINENS_' + [guid]::NewGuid().ToString('N')
  $previousPreference = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  $output = & reg.exe load "HKU\$mount" "$($Target.HivePath)" 2>&1
  if ($LASTEXITCODE -ne 0) {
    $detail = (@($output | ForEach-Object { "$_".Trim() } | Where-Object { $_ -and $_ -ne 'System.Management.Automation.RemoteException' }) -join ' ')
    throw "No se ha podido cargar el registro de '$($Target.Label)': $detail"
  }
  $ErrorActionPreference = $previousPreference
  try {
    return (& $ScriptBlock $mount)
  }
  finally {
    Dismount-UserHive -Name $mount
  }
}

# Reads a value from a hive mounted under HKEY_USERS. Returns an object with the value, so that lists are not unrolled
function Get-UserRegistryValue {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Root,
    [Parameter(Mandatory = $true)]
    [string]$SubKey,
    [Parameter(Mandatory = $true)]
    [string]$Property
  )
  $key = [Microsoft.Win32.Registry]::Users.OpenSubKey("$Root\$SubKey", $false)
  if ($null -eq $key) { return [PSCustomObject]@{ Value = $null } }
  try {
    return [PSCustomObject]@{ Value = $key.GetValue($Property, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames) }
  }
  finally {
    $key.Dispose()
  }
}

# Writes (or removes, if $Value is $null) a value in a hive mounted under HKEY_USERS
function Set-UserRegistryValue {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Root,
    [Parameter(Mandatory = $true)]
    [string]$SubKey,
    [Parameter(Mandatory = $true)]
    [string]$Property,
    [Parameter()]
    [AllowNull()]
    [object]$Value,
    [Parameter(Mandatory = $true)]
    [string]$ValueKind
  )

  if ($null -eq $Value) {
    $key = [Microsoft.Win32.Registry]::Users.OpenSubKey("$Root\$SubKey", $true)
    if ($null -eq $key) { return }
    try { $key.DeleteValue($Property, $false) } finally { $key.Dispose() }
    return
  }

  $data = switch ($ValueKind) {
    'DWord' {
      $number = ConvertTo-PolicyNumber $Value
      if ($null -eq $number -or $number -lt [int]::MinValue -or $number -gt [uint32]::MaxValue) { throw "Valor no válido para un DWORD: '$Value'." }
      if ($number -gt [int]::MaxValue) { [BitConverter]::ToInt32([BitConverter]::GetBytes([uint32]$number), 0) } else { [int]$number }
    }
    'QWord' {
      $number = ConvertTo-PolicyNumber $Value
      if ($null -eq $number) { throw "Valor no válido para un QWORD: '$Value'." }
      [long]$number
    }
    { $_ -in @('String', 'ExpandString') } { "$Value" }
    'MultiString' { , [string[]]@($Value | ForEach-Object { "$_" }) }
    default { throw "Tipo de valor de registro no soportado: '$ValueKind'." }
  }

  $key = [Microsoft.Win32.Registry]::Users.CreateSubKey("$Root\$SubKey")
  try {
    $key.SetValue($Property, $data, [Microsoft.Win32.RegistryValueKind]$ValueKind)
  }
  finally {
    $key.Dispose()
  }
}

# Converts the backup of a per-user registry policy into an ordered dictionary (profile id -> value). Backups taken
# before per-user support hold a single value read from the HKCU of the user that ran the tool: it is restored only there
function ConvertFrom-UserRegistryBackup {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value,
    [Parameter(Mandatory = $true)]
    [string]$ValueKind
  )

  $map = [ordered]@{}
  $isPerUser = ($Value -is [System.Collections.IDictionary] -or $Value -is [PSCustomObject]) -and "$($Value.Format)" -eq 'PerUser'
  if (-not $isPerUser) {
    if (-not (Test-RegistryBackupValue -Value $Value -ValueKind $ValueKind)) {
      throw "El valor de la copia de respaldo no es válido para un valor de registro de tipo '$ValueKind'."
    }
    $map[[System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value] = $Value
    return $map
  }

  $values = $Value.Profiles
  $pairs = @(
    if ($values -is [System.Collections.IDictionary]) { $values.Keys | ForEach-Object { [PSCustomObject]@{ Name = $_; Value = $values[$_] } } }
    elseif ($null -ne $values) { $values.PSObject.Properties | ForEach-Object { [PSCustomObject]@{ Name = $_.Name; Value = $_.Value } } }
  )
  foreach ($pair in $pairs) {
    if ("$($pair.Name)" -ne 'Default' -and "$($pair.Name)" -notmatch '\AS-1-5-21-\d+-\d+-\d+-\d+\z') {
      throw "La copia de respaldo contiene un perfil de usuario no válido: '$($pair.Name)'."
    }
    if (-not (Test-RegistryBackupValue -Value $pair.Value -ValueKind $ValueKind)) {
      throw "El valor de la copia de respaldo para '$($pair.Name)' no es válido para un valor de registro de tipo '$ValueKind'."
    }
    $map["$($pair.Name)"] = $pair.Value
  }
  return $map
}

# Text shown in the "Current" column: the common value, or the value of each profile when they differ
function Format-UserRegistryValue {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )
  $show = { param($v) if ($null -eq $v) { '(sin definir)' } elseif ($v -is [System.Array]) { $v -join ',' } else { "$v" } }
  $texts = @(foreach ($t in $PolicyMeta.UserTargets) {
      if ($PolicyMeta.UserErrors.Contains($t.Id)) { "$($t.Label): no se ha podido leer" }
      else { "$($t.Label): $(& $show $PolicyMeta.UserValues[$t.Id])" }
    })
  $distinct = @($PolicyMeta.UserValues.Values | ForEach-Object { & $show $_ } | Sort-Object -Unique)
  if ($PolicyMeta.UserErrors.Count -eq 0 -and $distinct.Count -eq 1) {
    $common = @($PolicyMeta.UserValues.Values)[0]
    return , $common
  }
  return , $texts
}

#endregion

# Handles registry policies under HKCU: they are applied to the registry of every user profile and of the Default
# profile, not only to the administrator that runs the tool
function Invoke-UserRegistryPolicy {
  param (
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyInfo,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter(Mandatory = $true)]
    [System.Collections.IDictionary]$Backup,
    [Parameter(Mandatory = $true)]
    [ValidateSet('Initialize', 'Test', 'Backup', 'Set', 'Restore', 'Assert', 'RestorePending')]
    [string]$Action
  )

  if (-not $PolicyMeta.Initialized -and $Action -ne "Initialize") {
    Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no ha sido inicializada, por lo que no se ejecutará la acción." -NoConsole
    return
  }

  $subKey = $PolicyMeta.Path -replace '^HKCU:\\', ''
  $property = $PolicyMeta.Property
  $valueKind = $PolicyMeta.ValueKind
  $prefix = "[$GroupName] [$($PolicyInfo.Name)]"

  # Profiles (by id) whose value differs from the backup and must be restored. Profiles that no longer exist or whose
  # registry cannot be loaded are left out: retrying would not help and they are reported as a manual action
  $getRestorePending = {
    param($Map)
    @(foreach ($id in $Map.Keys) {
        $target = @($PolicyMeta.UserTargets | Where-Object { $_.Id -eq $id })
        if ($target.Count -eq 0 -or $PolicyMeta.UserErrors.Contains($id)) { continue }
        if (-not (Test-PolicyValueEqual -Current $PolicyMeta.UserValues[$id] -Expected $Map[$id])) { $id }
      })
  }

  # Reports the profiles of the backup that cannot be restored (they no longer exist or their registry cannot be loaded)
  $reportRestoreUnavailable = {
    param($Map)
    $missing = @()
    $unloadable = @()
    foreach ($id in $Map.Keys) {
      $target = @($PolicyMeta.UserTargets | Where-Object { $_.Id -eq $id })
      if ($target.Count -eq 0) {
        Show-Warning "$prefix El perfil de usuario '$id' ya no existe en este equipo, por lo que no se restaurará."
        $missing += $id
      }
      elseif ($PolicyMeta.UserErrors.Contains($id)) {
        $unloadable += $target[0].Label
      }
    }
    $reasons = @()
    if ($missing.Count -gt 0) { $reasons += "los perfiles de usuario $($missing -join ', ') ya no existen en este equipo" }
    if ($unloadable.Count -gt 0) { $reasons += "no se ha podido cargar el registro de $($unloadable -join ', ') (vuelve a restaurar cuando esos perfiles no estén en uso)" }
    if ($reasons.Count -gt 0) {
      Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason "No se ha restaurado en todos los perfiles: $($reasons -join '; ')."
    }
  }

  # Profiles (by id) that do not comply and can be changed: only the ones saved in the backup are changed.
  # Throws if the backup is not valid, so that nothing is reported as adjusted without having been changed
  $getSetPending = {
    $allowed = $null
    if ($Backup.Contains($PolicyInfo.Name)) {
      try { $allowed = @((ConvertFrom-UserRegistryBackup -Value $Backup[$PolicyInfo.Name] -ValueKind $valueKind).Keys) }
      catch { throw "La copia de respaldo de la política no es válida, por lo que no se ajustará: $_" }
    }
    @(foreach ($id in $PolicyMeta.UserValues.Keys) {
        if ($null -ne $allowed -and $allowed -notcontains $id) { continue }
        if (-not (Test-RegistryPolicyCompliance -PolicyMeta $PolicyMeta -Value $PolicyMeta.UserValues[$id])) { $id }
      })
  }

  switch ($Action) {
    "Initialize" {
      try {
        $targets = Get-UserRegistryTarget
        # Checks that the policy is well defined before reading any hive
        $null = Test-RegistryPolicyCompliance -PolicyMeta $PolicyMeta -Value $null
      }
      catch {
        Exit-WithError "$prefix $_"
        return
      }

      $values = [ordered]@{}
      $errors = [ordered]@{}
      foreach ($target in $targets) {
        try {
          $read = Invoke-WithUserHive -Target $target -ScriptBlock { param($root) Get-UserRegistryValue -Root $root -SubKey $subKey -Property $property }
          $values[$target.Id] = $read.Value
        }
        catch {
          $errors[$target.Id] = "$_"
          Show-Warning "$prefix $_" -NoConsole
        }
      }

      $PolicyMeta | Add-Member -NotePropertyName UserTargets -NotePropertyValue $targets -Force
      $PolicyMeta | Add-Member -NotePropertyName UserValues -NotePropertyValue $values -Force
      $PolicyMeta | Add-Member -NotePropertyName UserErrors -NotePropertyValue $errors -Force

      # A profile whose registry cannot be read does not comply
      $allComply = $true
      foreach ($id in $values.Keys) {
        if (-not (Test-RegistryPolicyCompliance -PolicyMeta $PolicyMeta -Value $values[$id])) { $allComply = $false }
      }
      $PolicyMeta.IsValid = $allComply -and $errors.Count -eq 0
      $PolicyMeta.CurrentValue = Format-UserRegistryValue -PolicyMeta $PolicyMeta
      $PolicyMeta.Initialized = $true
    }
    "Test" {
      Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $PolicyMeta.ExpectedValue -CurrentValue $PolicyMeta.CurrentValue -ValidValue:$PolicyMeta.IsValid
    }
    "Backup" {
      Show-Info -Message "$prefix Creando copia de respaldo..." -NoConsole
      $Backup[$PolicyInfo.Name] = [PSCustomObject]@{
        Format   = 'PerUser'
        Profiles = [PSCustomObject]$PolicyMeta.UserValues
      }
      Save-Backup
    }
    "Set" {
      if ($PolicyMeta.IsValid) {
        Show-Info -Message "$prefix La política ya cumplía con el perfil."
        return
      }
      Show-Info -Message "$prefix Ajustando política en los perfiles de usuario..." -NoConsole
      try {
        $setPending = @(& $getSetPending)
      }
      catch {
        Exit-WithError "$prefix $_"
        return
      }
      $failures = @()
      foreach ($id in $setPending) {
        $target = @($PolicyMeta.UserTargets | Where-Object { $_.Id -eq $id })[0]
        try {
          $null = Invoke-WithUserHive -Target $target -ScriptBlock { param($root) Set-UserRegistryValue -Root $root -SubKey $subKey -Property $property -Value $PolicyMeta.ExpectedValue -ValueKind $valueKind }
        }
        catch {
          $failures += "$($target.Label): $_"
        }
      }
      if ($failures.Count -gt 0) {
        Exit-WithError "$prefix No se ha podido ajustar la política en: $($failures -join '; ')"
        return
      }
      Show-Success "$prefix Política ajustada correctamente."
    }
    "Restore" {
      try {
        $map = ConvertFrom-UserRegistryBackup -Value $Backup[$PolicyInfo.Name] -ValueKind $valueKind
      }
      catch {
        Exit-WithError "$prefix No se ha podido restaurar la copia de respaldo: $_"
        return
      }
      & $reportRestoreUnavailable $map
      $pending = & $getRestorePending $map
      if ($pending.Count -eq 0) {
        Show-Info -Message "$prefix La política ya tenía el valor original. No se realizará ninguna acción."
        return
      }
      Show-Info -Message "$prefix Restaurando copia de respaldo..." -NoConsole
      Register-AppliedChange
      $failures = @()
      foreach ($id in $pending) {
        $target = @($PolicyMeta.UserTargets | Where-Object { $_.Id -eq $id })[0]
        try {
          $null = Invoke-WithUserHive -Target $target -ScriptBlock { param($root) Set-UserRegistryValue -Root $root -SubKey $subKey -Property $property -Value $map[$id] -ValueKind $valueKind }
        }
        catch {
          $failures += "$($target.Label): $_"
        }
      }
      if ($failures.Count -gt 0) {
        Exit-WithError "$prefix No se ha podido restaurar la copia de respaldo en: $($failures -join '; ')"
        return
      }
      Show-Success "$prefix Copia de respaldo restaurada."
    }
    "RestorePending" {
      try {
        $map = ConvertFrom-UserRegistryBackup -Value $Backup[$PolicyInfo.Name] -ValueKind $valueKind
      }
      catch {
        # The restore reports the error
        Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $true
        return
      }
      & $reportRestoreUnavailable $map
      Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending ((& $getRestorePending $map).Count -gt 0)
    }
    "Assert" {
      Invoke-UserRegistryPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Initialize"
      switch ($Global:Info.Action) {
        "Set" {
          if ($PolicyMeta.IsValid) { return }
          try {
            $setPending = @(& $getSetPending)
          }
          catch {
            Exit-WithError "$prefix $_"
            return
          }
          if ($setPending.Count -gt 0) {
            $Global:AnyPolicyNotValidated = $true
            Show-Warning -Message "$prefix La política se encuentra desajustada. Reintentando..."
            Invoke-UserRegistryPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Set"
          }
          elseif ($PolicyMeta.UserErrors.Count -gt 0) {
            # Retrying would not help: the hive is in use or damaged
            $labels = @($PolicyMeta.UserTargets | Where-Object { $PolicyMeta.UserErrors.Contains($_.Id) } | ForEach-Object { $_.Label })
            Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason "No se ha podido cargar el registro de: $($labels -join ', '). Vuelve a aplicar el perfil cuando esos perfiles de usuario no estén en uso."
          }
          else {
            # Profiles that do not comply and were not saved in the backup (for example, their registry could not be
            # loaded when the backup was taken, or they were created during the execution) are never changed
            $labels = @($PolicyMeta.UserTargets | Where-Object {
                $PolicyMeta.UserValues.Contains($_.Id) -and -not (Test-RegistryPolicyCompliance -PolicyMeta $PolicyMeta -Value $PolicyMeta.UserValues[$_.Id])
              } | ForEach-Object { $_.Label })
            Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason "La política no se ha ajustado en: $($labels -join ', '), porque esos perfiles no figuraban en la copia de respaldo. Vuelve a aplicar el perfil."
          }
        }
        "Restore" {
          try {
            $map = ConvertFrom-UserRegistryBackup -Value $Backup[$PolicyInfo.Name] -ValueKind $valueKind
          }
          catch {
            Exit-WithError "$prefix No se ha podido restaurar la copia de respaldo: $_"
            return
          }
          if ((& $getRestorePending $map).Count -gt 0) {
            $Global:AnyPolicyNotValidated = $true
            Show-Warning -Message "$prefix La política no tiene el valor original. Reintentando..."
            Invoke-UserRegistryPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Restore"
          }
        }
      }
    }
  }
}

# Handles the execution of registry-based policies
function Invoke-RegistryPolicy {
  param (
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyInfo,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter(Mandatory = $true)]
    [System.Collections.IDictionary]$Backup,
    [Parameter(Mandatory = $true)]
    [ValidateSet('Initialize', 'Test', 'Backup', 'Set', 'Restore', 'Assert', 'RestorePending')]
    [string]$Action
  )

  # Policies under HKCU are applied to every user profile and to the Default profile
  if ($PolicyMeta.Path -match '^HKCU:\\') {
    Invoke-UserRegistryPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action $Action
    return
  }

  if (-not $PolicyMeta.Initialized -and $Action -ne "Initialize") {
    Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no ha sido inicializada, por lo que no se ejecutará la acción." -NoConsole
    return
  }

  switch ($Action) {
    "Initialize" {
      # Get current registry value
      try {
        $PolicyMeta.CurrentValue = (Get-ItemProperty -Path $PolicyMeta.Path -Name $PolicyMeta.Property -ErrorAction Stop) | Select-Object -ExpandProperty $PolicyMeta.Property
        if ($null -eq $PolicyMeta.CurrentValue) {
          if ($PolicyMeta.ValueKind -eq "MultiString") {
            $PolicyMeta.CurrentValue = @()
          }
          elseif ($PolicyMeta.ValueKind -eq "String") {
            $PolicyMeta.CurrentValue = ""
          }
        }
      }
      catch {
        $PolicyMeta.CurrentValue = $null
      }

      # Validate current value against policy
      $PolicyMeta.IsValid = $false
      try {
        $PolicyMeta.IsValid = Test-RegistryPolicyCompliance -PolicyMeta $PolicyMeta -Value $PolicyMeta.CurrentValue
      }
      catch {
        Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] $_"
        return
      }
      $PolicyMeta.Initialized = $true
    }
    "Test" {
      Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $PolicyMeta.ExpectedValue -CurrentValue $PolicyMeta.CurrentValue -ValidValue:$PolicyMeta.IsValid
    }
    "Backup" {
      # Take a backup
      Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Creando copia de respaldo..." -NoConsole
      $Backup[$PolicyInfo.Name] = $PolicyMeta.CurrentValue
      Save-Backup
    }
    "Set" {
      if ($PolicyMeta.IsValid) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política ya cumplía con el perfil."
      }
      else {
        # Apply the policy
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Ajustando política..." -NoConsole
        try {
          # Verify if the registry path exists
          if (-not (Test-Path -Path $PolicyMeta.Path)) {
            Show-Info -Message "La ruta de registro '$($PolicyMeta.Path)' no existe. Creándola..." -NoConsole
            New-RegistryPath -Path $PolicyMeta.Path
          }

          if ($null -eq $PolicyMeta.ExpectedValue) {
            if (Get-ItemProperty -Path $PolicyMeta.Path -Name $PolicyMeta.Property -ErrorAction SilentlyContinue) {
              Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Se eliminará la propiedad del registro." -NoConsole
              Remove-ItemProperty -Path $PolicyMeta.Path -Name $PolicyMeta.Property -ErrorAction Stop
            }
            else {
              Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La propiedad '$($PolicyMeta.Property)' ya estaba eliminada, por lo que no se ha realizado ninguna acción." -NoConsole
            }
          }
          else {
            New-ItemProperty -Path $PolicyMeta.Path -Name $PolicyMeta.Property -Value $PolicyMeta.ExpectedValue -Type $PolicyMeta.ValueKind -ErrorAction Stop -Force | Out-Null
          }
          Show-Success "[$GroupName] [$($PolicyInfo.Name)] Política ajustada correctamente."
        }
        catch {
          Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No se ha podido ajustar la política: $_"
          return
        }
      }
    }
    "Restore" {
      if (Test-PolicyValueEqual -Current $PolicyMeta.CurrentValue -Expected $Backup[$PolicyInfo.Name]) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política ya tenía el valor original. No se realizará ninguna acción."
      }
      else {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Restaurando copia de respaldo..." -NoConsole
        try {
          if (-not (Test-RegistryBackupValue -Value $Backup[$PolicyInfo.Name] -ValueKind $PolicyMeta.ValueKind)) {
            throw "El valor de la copia de respaldo no es válido para un valor de registro de tipo '$($PolicyMeta.ValueKind)'."
          }
          if ($null -eq $Backup[$PolicyInfo.Name]) {
            if (Get-ItemProperty -Path $PolicyMeta.Path -Name $PolicyMeta.Property -ErrorAction SilentlyContinue) {
              Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Se eliminará la propiedad del registro." -NoConsole
              Register-AppliedChange
              Remove-ItemProperty -Path $PolicyMeta.Path -Name $PolicyMeta.Property -ErrorAction Stop
            }
            else {
              Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La propiedad '$($PolicyMeta.Property)' ya estaba eliminada, por lo que no se ha realizado ninguna acción." -NoConsole
            }
          }
          else {
            Register-AppliedChange
            New-ItemProperty -Path $PolicyMeta.Path -Name $PolicyMeta.Property -Value $Backup[$PolicyInfo.Name] -Type $PolicyMeta.ValueKind -ErrorAction Stop -Force | Out-Null
          }
          Show-Success "[$GroupName] [$($PolicyInfo.Name)] Copia de respaldo restaurada."
        }
        catch {
          Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No se ha podido restaurar la copia de respaldo: $_"
          return
        }
      }
    }
    "RestorePending" {
      Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending (-not (Test-RegistryRestoreMatch -PolicyMeta $PolicyMeta -BackupValue $Backup[$PolicyInfo.Name]))
    }
    "Assert" {
      Invoke-RegistryPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Initialize"
      switch ($Global:Info.Action) {
        "Set" {
          if (-not $PolicyMeta.IsValid) {
            $Global:AnyPolicyNotValidated = $true
            Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política se encuentra desajustada. Reintentando..."
            Invoke-RegistryPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Set"
          }
        }
        "Restore" {
          $isValid = Test-RegistryRestoreMatch -PolicyMeta $PolicyMeta -BackupValue $Backup[$PolicyInfo.Name]
          if (-not $isValid) {
            $Global:AnyPolicyNotValidated = $true
            Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no tiene el valor original. Reintentando..."
            Invoke-RegistryPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Restore"
          }
        }
      }
    }
    Default {
      Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Acción '$($Action)' no soportada."
      return
    }
  }
}

# Handles the execution of security policies using secedit
function Invoke-SecurityPolicy {
  param (
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyInfo,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter(Mandatory = $true)]
    [System.Collections.IDictionary]$Backup,
    [Parameter(Mandatory = $true)]
    [ValidateSet('Initialize', 'Test', 'Backup', 'Set', 'Restore', 'Assert', 'RestorePending')]
    [string]$Action
  )

  # Exports the security policy once and caches it in $Global:SecpolLines. The cache is cleared after
  # every change (Invoke-SecurityTemplate) and before every validation iteration
  function Read-Secpol {
    if ($null -eq $Global:SecpolLines) {
      try {
        $Global:SecpolLines = Export-SecurityPolicyLines
      }
      catch {
        Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Error al exportar la configuración de seguridad del sistema: $_"
        return $false
      }
    }
    return $true
  }

  # Writes a single setting of the policy area, validating it first
  function Set-SecurityPolicyValue {
    param(
      [AllowNull()]
      [object]$Value
    )
    if (-not (Test-SecurityTemplateEntry -Property $PolicyMeta.Property -Value $Value)) {
      throw "El valor '$Value' contiene caracteres no permitidos o tiene un formato no válido para '$($PolicyMeta.Property)'."
    }
    $settings = [ordered]@{}
    $settings[$PolicyMeta.Property] = $Value
    Invoke-SecurityTemplate -Area $PolicyMeta.Area -Settings $settings
  }

  if (-not $PolicyMeta.Initialized -and $Action -ne "Initialize") {
    Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no ha sido inicializada, por lo que no se ejecutará la acción." -NoConsole
    return
  }

  switch ($Action) {
    "Initialize" {
      if (-not (Read-Secpol)) { return }

      # Get the current value of the property
      $PolicyMeta.CurrentValue = Get-SecurityPolicyLineValue -Lines $Global:SecpolLines -Property $PolicyMeta.Property

      $PolicyMeta.IsValid = $false
      switch ($PolicyMeta.ComparisonMethod) {
        "AllowedValues" {
          if ($PolicyMeta.AllowedValues -contains $PolicyMeta.CurrentValue) {
            if (-not $Global:Config.EnforceMinimumPolicyValues -or $PolicyMeta.CurrentValue -eq $PolicyMeta.ExpectedValue) {
              $PolicyMeta.IsValid = $true
            }
          }
        }
        { $_ -in @("GreaterOrEqual", "LessOrEqual") } {
          $PolicyMeta.IsValid = Test-PolicyNumericValue -Current $PolicyMeta.CurrentValue -Expected $PolicyMeta.ExpectedValue -Method $PolicyMeta.ComparisonMethod `
            -MinimumValue $PolicyMeta.MinimumValue -MaximumValue $PolicyMeta.MaximumValue -EnforceExpectedValue:([bool]$Global:Config.EnforceMinimumPolicyValues)
        }
        "PrivilegeSet" {
          function ConvertTo-SidToken {
            param(
              [string]$Identity,
              [string]$context
            )

            try {
              $sid = (New-Object System.Security.Principal.NTAccount($Identity)).Translate([System.Security.Principal.SecurityIdentifier]).Value
              return "*$sid"
            }
            catch {
              if (-not $Global:Config.RemoveUnknownPrivilegeSetEntries) {
                Exit-WithError -Message "[$GroupName] [$($PolicyInfo.Name)] No se pudo convertir '$Identity', $context, a su SID. Para poder ajustar la política, habilita 'RemoveUnknownPrivilegeSetEntries' en la configuración."
              }
              return
            }
          }

          function ConvertTo-NormalizedPrivilegeSet {
            param(
              [object]$Source,
              [string]$contextForErrors
            )

            if ($null -eq $Source) { return , @() }

            $items =
            if ($Source -is [string]) { $Source.Split(',', [System.StringSplitOptions]::RemoveEmptyEntries) }
            elseif ($Source -is [System.Array]) { $Source }
            else { @($Source) }

            $tokens = foreach ($raw in $items) {
              $t = $raw.ToString().Trim()
              if (-not $t) { continue }
              # Allow already-SID tokens (start with '*') as-is; otherwise try to convert to SID
              $sidToken = if ($t[0] -eq '*') { $t } else { ConvertTo-SidToken -Identity $t -context $contextForErrors }
              # If conversion failed and removal of unknown entries is enabled, skip it
              if ($null -eq $sidToken -and $Global:Config.RemoveUnknownPrivilegeSetEntries) { continue }
              # If conversion failed and removal is not enabled, keep the original token
              elseif ($null -eq $sidToken) { $sidToken = $t }
              $sidToken
            }

            return , (@(@($tokens) | Sort-Object -Unique))
          }

          $currentSet = ConvertTo-NormalizedPrivilegeSet -Source $PolicyMeta.CurrentValue -contextForErrors "presente en '$($PolicyMeta.Property)' dentro de la configuración de seguridad del sistema"
          $expectedSet = ConvertTo-NormalizedPrivilegeSet -Source $PolicyMeta.ExpectedValue -contextForErrors "presente en los valores esperados para la política"

          $PolicyMeta.IsValid = -not (Compare-Object -ReferenceObject $currentSet -DifferenceObject $expectedSet)

          if ($null -ne $PolicyMeta.CurrentValue) {
            $PolicyMeta.CurrentValue = $currentSet -join ","
          }
          $PolicyMeta.ExpectedValue = ($expectedSet -join ",")
        }
        "NotEmpty" {
          if ($null -ne $PolicyMeta.CurrentValue -and $PolicyMeta.CurrentValue.ToString().Trim() -ne '') {
            $PolicyMeta.IsValid = $true
          }
        }
        Default {
          Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Método de comparación '$($PolicyMeta.ComparisonMethod)' no soportado."
          return
        }
      }

      $PolicyMeta.Initialized = $true
    }
    "Test" {
      Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $PolicyMeta.ExpectedValue -CurrentValue $PolicyMeta.CurrentValue -ValidValue:($PolicyMeta.IsValid)
    }
    "Backup" {
      # Backup
      Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Creando copia de respaldo..." -NoConsole
      $Backup[$PolicyInfo.Name] = $PolicyMeta.CurrentValue
      Save-Backup
    }
    "Set" {
      if ($PolicyMeta.IsValid) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política ya cumplía con el perfil."
      }
      else {
        # Apply only this setting, with a minimal template and a temporary database
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Ajustando política..." -NoConsole
        try {
          Set-SecurityPolicyValue -Value $PolicyMeta.ExpectedValue
          Show-Success "[$GroupName] [$($PolicyInfo.Name)] Política ajustada correctamente."
        }
        catch {
          Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No se ha podido ajustar la política: $_"
          return
        }
      }
    }
    "Restore" {
      $backupValue = $Backup[$PolicyInfo.Name]
      if (Test-PolicyValueEqual -Current $PolicyMeta.CurrentValue -Expected $backupValue) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política ya tenía el valor original. No se realizará ninguna acción."
      }
      elseif ($null -eq $backupValue -and $PolicyMeta.Area -ne 'Privilege Rights') {
        # secedit cannot remove a setting from the policy: an empty value is only meaningful for user rights
        Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no tenía un valor definido originalmente y no se puede eliminar con secedit, por lo que se mantiene el valor actual."
      }
      else {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Restaurando copia de respaldo..." -NoConsole
        Register-AppliedChange
        try {
          Set-SecurityPolicyValue -Value $backupValue
          Show-Success "[$GroupName] [$($PolicyInfo.Name)] Copia de respaldo restaurada."
        }
        catch {
          Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No se ha podido restaurar la copia de respaldo: $_"
          return
        }
      }
    }
    "RestorePending" {
      $backupValue = $Backup[$PolicyInfo.Name]
      $pending = -not (Test-PolicyValueEqual -Current $PolicyMeta.CurrentValue -Expected $backupValue)
      if ($pending -and $null -eq $backupValue -and $PolicyMeta.Area -ne 'Privilege Rights') {
        # secedit cannot remove a setting from the policy: an empty value is only meaningful for user rights
        $reason = 'La política no tenía un valor definido originalmente y no se puede eliminar con secedit, por lo que se mantiene el valor actual.'
        Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] $reason"
        Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $true -Unavailable -Reason $reason
        return
      }
      Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $pending
    }
    "Assert" {
      Invoke-SecurityPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Initialize"
      switch ($Global:Info.Action) {
        "Set" {
          if (-not $PolicyMeta.IsValid) {
            $Global:AnyPolicyNotValidated = $true
            Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política se encuentra desajustada. Reintentando..."
            Invoke-SecurityPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Set"
          }
        }
        "Restore" {
          $backupValue = $Backup[$PolicyInfo.Name]
          $restorable = $null -ne $backupValue -or $PolicyMeta.Area -eq 'Privilege Rights'
          if ($restorable -and -not (Test-PolicyValueEqual -Current $PolicyMeta.CurrentValue -Expected $backupValue)) {
            $Global:AnyPolicyNotValidated = $true
            Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no tiene el valor original. Reintentando..."
            Invoke-SecurityPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Restore"
          }
        }
      }
    }
    Default {
      Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Acción '$($Action)' no soportada."
      return
    }
  }
}

# Handles the execution of service policies
function Invoke-ServicePolicy {
  param (
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyInfo,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter(Mandatory = $true)]
    [System.Collections.IDictionary]$Backup,
    [Parameter(Mandatory = $true)]
    [ValidateSet('Initialize', 'Test', 'Backup', 'Set', 'Restore', 'Assert', 'RestorePending')]
    [string]$Action
  )

  if (-not $PolicyMeta.Initialized -and $Action -ne "Initialize") {
    Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no ha sido inicializada, por lo que no se ejecutará la acción." -NoConsole
    return
  }

  switch ($Action) {
    "Initialize" {
      # Detect service presence
      $svc = Get-Service -Name $PolicyMeta.ServiceName -ErrorAction SilentlyContinue
      if (-not $svc) {
        $PolicyMeta.IsValid = $true
        return
      }
      $PolicyMeta.CurrentValue = $svc.StartType
      $PolicyMeta.IsValid = $null -ne (ConvertTo-ServiceStartValue $PolicyMeta.CurrentValue) -and
        (ConvertTo-ServiceStartValue $PolicyMeta.CurrentValue) -eq (ConvertTo-ServiceStartValue $PolicyMeta.ExpectedValue)

      $PolicyMeta.Initialized = $true
    }
    "Test" {
      Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $PolicyMeta.ExpectedValue -CurrentValue $PolicyMeta.CurrentValue -ValidValue:$PolicyMeta.IsValid
    }
    "Backup" {
      # Take a backup
      Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Creando copia de respaldo..." -NoConsole
      $Backup[$PolicyInfo.Name] = $PolicyMeta.CurrentValue
      Save-Backup
    }
    "Set" {
      if ($PolicyMeta.IsValid) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política ya cumplía con el perfil."
      }
      else {
        # Apply the policy
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Ajustando política..." -NoConsole
        try {
          Set-Service -Name $PolicyMeta.ServiceName -StartupType $PolicyMeta.ExpectedValue -ErrorAction Stop
          Show-Success "[$GroupName] [$($PolicyInfo.Name)] Política ajustada correctamente."
        }
        catch {
          # Fallback: try to set StartupType via registry 'Start' value
          try {
            $targetStart = ConvertTo-ServiceStartValue $PolicyMeta.ExpectedValue
            if ($null -eq $targetStart) {
              Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Tipo de inicio esperado '$($PolicyMeta.ExpectedValue)' no soportado para ajuste por registro."
              return
            }

            $svcRegPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$($PolicyMeta.ServiceName)"
            if (-not (Test-Path -Path $svcRegPath)) {
              Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No existe la clave de servicio en el registro: $svcRegPath"
              return
            }

            New-ItemProperty -Path $svcRegPath -Name 'Start' -Value $targetStart -PropertyType DWord -Force -ErrorAction Stop | Out-Null
            Show-Success "[$GroupName] [$($PolicyInfo.Name)] Política ajustada correctamente."
          }
          catch {
            Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No se ha podido ajustar la política a través del registro: $_"
            return
          }
        }
      }
    }
    "Restore" {
      if ($null -eq $Backup[$PolicyInfo.Name]) {
        Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La copia de respaldo no contiene un valor para este servicio, por lo que se mantiene el valor actual."
        return
      }
      # The backup file could have been modified: accept only valid start types (0-4 or their names)
      $backupStart = ConvertTo-ServiceStartValue $Backup[$PolicyInfo.Name]
      if ($null -eq $backupStart) {
        Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] La copia de respaldo contiene un tipo de inicio no válido: '$($Backup[$PolicyInfo.Name])'."
        return
      }
      if ((ConvertTo-ServiceStartValue $PolicyMeta.CurrentValue) -eq $backupStart) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política ya tenía el valor original. No se realizará ninguna acción."
      }
      else {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Restaurando copia de respaldo..." -NoConsole
        Register-AppliedChange
        try {
          Set-Service -Name $PolicyMeta.ServiceName -StartupType $backupStart -ErrorAction Stop
          Show-Success "[$GroupName] [$($PolicyInfo.Name)] Copia de respaldo restaurada."
        }
        catch {
          # Fallback: try to set StartupType via registry 'Start' value
          try {
            $svcRegPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$($PolicyMeta.ServiceName)"
            if (-not (Test-Path -Path $svcRegPath)) {
              Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No existe la clave de servicio en el registro: $svcRegPath"
              return
            }

            New-ItemProperty -Path $svcRegPath -Name 'Start' -Value $backupStart -PropertyType DWord -Force -ErrorAction Stop | Out-Null
            Show-Success "[$GroupName] [$($PolicyInfo.Name)] Copia de respaldo restaurada."
          }
          catch {
            Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No se ha podido restaurar la copia de respaldo a través del registro: $_"
            return
          }
        }
      }
    }
    "RestorePending" {
      if ($null -eq $Backup[$PolicyInfo.Name]) {
        $reason = 'La copia de respaldo no contiene un valor para este servicio, por lo que se mantiene el valor actual.'
        Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] $reason"
        Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $true -Unavailable -Reason $reason
        return
      }
      $backupStart = ConvertTo-ServiceStartValue $Backup[$PolicyInfo.Name]
      # An invalid start type is planned, so that the restore reports it
      $pending = ($null -eq $backupStart) -or ((ConvertTo-ServiceStartValue $PolicyMeta.CurrentValue) -ne $backupStart)
      Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $pending
    }
    "Assert" {
      Invoke-ServicePolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Initialize"
      switch ($Global:Info.Action) {
        "Set" {
          if (-not $PolicyMeta.IsValid) {
            $Global:AnyPolicyNotValidated = $true
            Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política se encuentra desajustada. Reintentando..."
            Invoke-ServicePolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Set"
          }
        }
        "Restore" {
          if ($null -ne $Backup[$PolicyInfo.Name] -and (ConvertTo-ServiceStartValue $PolicyMeta.CurrentValue) -ne (ConvertTo-ServiceStartValue $Backup[$PolicyInfo.Name])) {
            $Global:AnyPolicyNotValidated = $true
            Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no tiene el valor original. Reintentando..."
            Invoke-ServicePolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Restore"
          }
        }
      }
    }
    Default {
      Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Acción '$($Action)' no soportada."
      return
    }
  }
}