###############################################################################
# Policy.Registry.ps1
# Execution of registry policies
###############################################################################

# Registry value kinds (names of [Microsoft.Win32.RegistryValueKind]) that the policies and the backups can use
function Get-SupportedRegistryValueKind {
  return , @('String', 'ExpandString', 'Binary', 'DWord', 'MultiString', 'QWord')
}

# Name of a registry value kind as regedit shows it (REG_DWORD...), for the messages
function Get-RegistryValueKindLabel {
  param(
    [Parameter()]
    [AllowNull()]
    [string]$Kind
  )
  switch ($Kind) {
    'String' { return 'REG_SZ' }
    'ExpandString' { return 'REG_EXPAND_SZ' }
    'Binary' { return 'REG_BINARY' }
    'DWord' { return 'REG_DWORD' }
    'MultiString' { return 'REG_MULTI_SZ' }
    'QWord' { return 'REG_QWORD' }
    default { return "$Kind" }
  }
}

# Removes repeated backslashes and the trailing backslash of a registry path, so that two spellings of the same key
# compare equal (paths are compared case-insensitively)
function ConvertTo-NormalizedRegistryPath {
  param(
    [Parameter()]
    [AllowNull()]
    [string]$Path
  )
  if (-not $Path) { return '' }
  return (($Path.Trim() -replace '\\{2,}', '\').TrimEnd('\'))
}

# True if $Key is the key $Path or one of its parent keys (used to check the keys of a backup before removing them)
function Test-RegistryKeyAncestor {
  param(
    [Parameter()]
    [AllowNull()]
    [string]$Key,
    [Parameter(Mandatory = $true)]
    [string]$Path
  )
  $normalizedKey = ConvertTo-NormalizedRegistryPath $Key
  $normalizedPath = ConvertTo-NormalizedRegistryPath $Path
  if (-not $normalizedKey -or $normalizedKey -notmatch '^[A-Za-z]+:\\.+') { return $false }
  # A key path never contains '..': the check only rejects values written by hand
  if ($normalizedKey -match '(^|\\)\.\.(\\|$)') { return $false }
  return ($normalizedPath -ieq $normalizedKey -or $normalizedPath.StartsWith("$normalizedKey\", [System.StringComparison]::OrdinalIgnoreCase))
}

# Splits a registry path of the policies (HKLM:\..., HKCU:\...) into its base key and subkey
function ConvertTo-RegistryKeyLocation {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path
  )
  $normalized = ConvertTo-NormalizedRegistryPath $Path
  if ($normalized -notmatch '^(?<drive>HKLM|HKCU):\\(?<sub>.+)$') {
    throw "Ruta de registro no válida: '$Path'."
  }
  $drive = $Matches['drive'].ToUpperInvariant()
  $subKey = $Matches['sub']
  $root = if ($drive -eq 'HKLM') { [Microsoft.Win32.Registry]::LocalMachine } else { [Microsoft.Win32.Registry]::CurrentUser }
  return [PSCustomObject]@{ Drive = $drive; Root = $root; SubKey = $subKey }
}

# Returns the subkeys (relative to $BaseKey) of $SubKey that do not exist, from the outermost to the innermost. They are
# the keys that writing the value creates, which restoring removes again when they are empty
function Get-RegistryMissingSubKey {
  param(
    [Parameter(Mandatory = $true)]
    [Microsoft.Win32.RegistryKey]$BaseKey,
    [Parameter(Mandatory = $true)]
    [string]$SubKey
  )
  $missing = New-Object System.Collections.Generic.List[string]
  $current = ''
  foreach ($segment in $SubKey.Split('\')) {
    if (-not $segment) { continue }
    $current = if ($current) { "$current\$segment" } else { $segment }
    # The subkeys of a key that does not exist do not exist either
    if ($missing.Count -gt 0) { $missing.Add($current); continue }
    $key = $null
    try { $key = $BaseKey.OpenSubKey($current, $false) }
    catch { $key = $null; continue } # The key exists, but cannot be read
    if ($null -eq $key) { $missing.Add($current) } else { $key.Dispose() }
  }
  return , $missing.ToArray()
}

# Converts the data read from the registry into the value used by the policies and the backups: a REG_DWORD is read
# as Int32 and values above 2 GiB would be negative, so they are converted to their unsigned value; REG_MULTI_SZ stays a
# list, even with one element; REG_BINARY becomes a list of numbers, which is stored the same way in JSON in every
# version of PowerShell
function ConvertFrom-RegistryData {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Data,
    [Parameter()]
    [AllowNull()]
    [string]$Kind
  )
  if ($null -eq $Data) { return $null }
  switch ($Kind) {
    'DWord' {
      $number = ConvertTo-PolicyNumber $Data
      if ($null -ne $number -and $number -lt 0 -and $number -ge [int]::MinValue) {
        return [long][BitConverter]::ToUInt32([BitConverter]::GetBytes([int]$number), 0)
      }
      return $Data
    }
    'MultiString' { return , [string[]]@($Data | ForEach-Object { "$_" }) }
    { $_ -in @('String', 'ExpandString') } { return "$Data" }
    'Binary' { return , [int[]]@($Data | ForEach-Object { [int]$_ }) }
    default { return $Data }
  }
}

# Converts a policy or backup value into the data written to the registry with the given kind. Throws if the value does
# not fit the kind
function ConvertTo-RegistryData {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value,
    [Parameter(Mandatory = $true)]
    [string]$ValueKind
  )
  switch ($ValueKind) {
    'DWord' {
      $number = ConvertTo-PolicyNumber $Value
      if ($null -eq $number -or $number -lt [int]::MinValue -or $number -gt [uint32]::MaxValue) { throw "Valor no válido para un DWORD: '$Value'." }
      # RegistryKey.SetValue stores a DWORD from an Int32: values above Int32.MaxValue are passed with the same bits
      if ($number -gt [int]::MaxValue) { return [BitConverter]::ToInt32([BitConverter]::GetBytes([uint32]$number), 0) }
      return [int]$number
    }
    'QWord' {
      $number = ConvertTo-PolicyNumber $Value
      if ($null -eq $number) { throw "Valor no válido para un QWORD: '$Value'." }
      return [long]$number
    }
    { $_ -in @('String', 'ExpandString') } { return "$Value" }
    'MultiString' { return , [string[]]@($Value | ForEach-Object { "$_" }) }
    'Binary' {
      $bytes = @(foreach ($item in @($Value)) {
          $number = ConvertTo-PolicyNumber $item
          if ($null -eq $number -or $number -lt 0 -or $number -gt 255) { throw "Valor no válido para un valor binario: '$item'." }
          [byte]$number
        })
      return , [byte[]]$bytes
    }
    default { throw "Tipo de valor de registro no soportado: '$ValueKind'." }
  }
}

# Reads a value of the machine registry. Returns an object (Exists, Value, Kind, MissingKeys), so that lists are not
# unrolled (a REG_MULTI_SZ with one element stays a list) and REG_EXPAND_SZ values are not expanded. MissingKeys holds
# the keys of the path that do not exist (full paths, outermost first)
function Get-RegistryValueInfo {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path,
    [Parameter(Mandatory = $true)]
    [string]$Property
  )
  $location = ConvertTo-RegistryKeyLocation -Path $Path
  $key = $location.Root.OpenSubKey($location.SubKey, $false)
  if ($null -eq $key) {
    $missing = Get-RegistryMissingSubKey -BaseKey $location.Root -SubKey $location.SubKey
    $missingKeys = @($missing | ForEach-Object { "$($location.Drive):\$_" })
    return [PSCustomObject]@{ Exists = $false; Value = $null; Kind = $null; MissingKeys = $missingKeys }
  }
  try {
    if (@($key.GetValueNames()) -notcontains $Property) {
      return [PSCustomObject]@{ Exists = $false; Value = $null; Kind = $null; MissingKeys = @() }
    }
    $kind = $key.GetValueKind($Property).ToString()
    $value = ConvertFrom-RegistryData -Data ($key.GetValue($Property, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)) -Kind $kind
    return [PSCustomObject]@{ Exists = $true; Value = $value; Kind = $kind; MissingKeys = @() }
  }
  finally {
    $key.Dispose()
  }
}

# Removes the given subkeys of $BaseKey that are empty (no values and no subkeys), the innermost first. Keys that are
# not empty are kept: another policy or program uses them. The cleanup is best-effort: the value has already been
# restored, so a key that cannot be removed is only logged
function Remove-RegistryEmptySubKey {
  param(
    [Parameter(Mandatory = $true)]
    [Microsoft.Win32.RegistryKey]$BaseKey,
    [Parameter()]
    [AllowNull()]
    [AllowEmptyCollection()]
    [string[]]$SubKeys
  )
  foreach ($subKey in @($SubKeys | Where-Object { $_ } | Sort-Object -Property Length -Descending)) {
    try {
      $key = $BaseKey.OpenSubKey($subKey, $false)
      if ($null -eq $key) { continue }
      $isEmpty = $false
      try { $isEmpty = $key.SubKeyCount -eq 0 -and $key.ValueCount -eq 0 } finally { $key.Dispose() }
      if (-not $isEmpty) { continue }
      $separator = $subKey.LastIndexOf('\')
      if ($separator -lt 0) {
        $BaseKey.DeleteSubKey($subKey, $false)
        continue
      }
      $parent = $BaseKey.OpenSubKey($subKey.Substring(0, $separator), $true)
      if ($null -eq $parent) { continue }
      try { $parent.DeleteSubKey($subKey.Substring($separator + 1), $false) } finally { $parent.Dispose() }
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      Show-Warning -Message "No se ha podido eliminar la clave de registro vacía '$subKey': $_" -NoConsole
    }
  }
}

# Writes a value of the machine registry with the given kind, creating the missing keys, or removes it if $Value is
# $null. When removing, the keys in $RemoveKeys (full paths, created by the tool when it applied the policy) are removed
# too if they are left empty
function Set-RegistryPolicyValue {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path,
    [Parameter(Mandatory = $true)]
    [string]$Property,
    [Parameter()]
    [AllowNull()]
    [object]$Value,
    [Parameter(Mandatory = $true)]
    [string]$ValueKind,
    [Parameter()]
    [AllowNull()]
    [AllowEmptyCollection()]
    [string[]]$RemoveKeys
  )
  $location = ConvertTo-RegistryKeyLocation -Path $Path

  if ($null -eq $Value) {
    $key = $location.Root.OpenSubKey($location.SubKey, $true)
    if ($null -ne $key) {
      try { $key.DeleteValue($Property, $false) } finally { $key.Dispose() }
    }
    $subKeys = @(foreach ($k in @($RemoveKeys | Where-Object { $_ })) {
        if (Test-RegistryKeyAncestor -Key $k -Path $Path) { (ConvertTo-RegistryKeyLocation -Path $k).SubKey }
      })
    if ($subKeys.Count -gt 0) {
      Remove-RegistryEmptySubKey -BaseKey $location.Root -SubKeys $subKeys
    }
    return
  }

  $data = ConvertTo-RegistryData -Value $Value -ValueKind $ValueKind
  $key = $location.Root.CreateSubKey($location.SubKey)
  try {
    $key.SetValue($Property, $data, [Microsoft.Win32.RegistryValueKind]$ValueKind)
  }
  finally {
    $key.Dispose()
  }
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
    # Backups of 2.0.0 may hold a number for a value that the policy now declares as text (ScRemoveOption...)
    { $_ -in @('String', 'ExpandString') } { return ($Value -is [string] -or $null -ne (ConvertTo-PolicyNumber $Value)) }
    'MultiString' {
      if ($Value -is [string]) { return $true }
      if ($Value -is [System.Collections.IDictionary]) { return $false }
      if ($Value -is [System.Collections.IEnumerable]) {
        foreach ($item in $Value) { if ($item -isnot [string]) { return $false } }
        return $true
      }
      return $false
    }
    'Binary' {
      if ($Value -is [string] -or $Value -is [System.Collections.IDictionary] -or $Value -isnot [System.Collections.IEnumerable]) { return $false }
      foreach ($item in $Value) {
        $number = ConvertTo-PolicyNumber $item
        if ($null -eq $number -or $number -lt 0 -or $number -gt 255) { return $false }
      }
      return $true
    }
    default { return $false }
  }
}

# Validates the part of a backup entry (format 3) that describes one registry value: Value, Exists, Kind and
# CreatedKeys. $Path is the key of the value: the created keys must be that key or one of its parents. Returns the
# normalized fields or throws
function ConvertFrom-RegistryEntryValue {
  param(
    [Parameter(Mandatory = $true)]
    [object]$Entry,
    [Parameter(Mandatory = $true)]
    [string]$Path,
    [Parameter()]
    [string]$Context = ''
  )
  $suffix = if ($Context) { " ($Context)" } else { '' }
  $exists = Get-PropertyValue $Entry 'Exists'
  if ($exists -isnot [bool]) { throw "La copia de respaldo no indica si el valor existía$suffix." }
  $kind = "$(Get-PropertyValue $Entry 'Kind')"
  if ((Get-SupportedRegistryValueKind) -notcontains $kind) { throw "La copia de respaldo contiene un tipo de valor de registro no soportado$($suffix): '$kind'." }
  $value = Get-PropertyValue $Entry 'Value'
  if ($exists -and $null -eq $value) { throw "La copia de respaldo indica que el valor existía, pero no contiene su valor$suffix." }
  if (-not $exists -and $null -ne $value) { throw "La copia de respaldo indica que el valor no existía, pero contiene un valor$suffix." }
  if (-not (Test-RegistryBackupValue -Value $value -ValueKind $kind)) {
    throw "El valor de la copia de respaldo$suffix no es válido para un valor de registro de tipo '$kind'."
  }
  $keys = Get-PropertyValue $Entry 'CreatedKeys'
  $createdKeys = @(foreach ($k in @($keys)) {
      if ($null -eq $k) { continue }
      if ($k -isnot [string] -or -not (Test-RegistryKeyAncestor -Key $k -Path $Path)) {
        throw "La copia de respaldo contiene una clave creada que no pertenece a la ruta de la política$($suffix): '$k'."
      }
      $k
    })
  if ($kind -eq 'DWord') { $value = ConvertFrom-RegistryData -Data $value -Kind 'DWord' }
  return [PSCustomObject]@{ Exists = $exists; Value = $value; Kind = $kind; CreatedKeys = $createdKeys }
}

# Reads the backup entry of a machine registry policy. It may be the value saved by 2.0.0 ($null if the value did not
# exist) or an entry of format 3: @{ WinEnsBackupEntry = 3; Value; Exists; Path; Property; Kind; CreatedKeys }.
# Returns @{ Legacy; Exists; Value; Kind; Path; Property; CreatedKeys } or throws if the entry is not valid
function ConvertFrom-RegistryBackupEntry {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Entry,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )

  $isEntry = ($Entry -is [System.Collections.IDictionary] -or $Entry -is [PSCustomObject]) -and "$(Get-PropertyValue $Entry 'WinEnsBackupEntry')" -eq '3'
  if (-not $isEntry) {
    if (-not (Test-RegistryBackupValue -Value $Entry -ValueKind $PolicyMeta.ValueKind)) {
      throw "El valor de la copia de respaldo no es válido para un valor de registro de tipo '$($PolicyMeta.ValueKind)'."
    }
    $value = $Entry
    if ($PolicyMeta.ValueKind -eq 'DWord') { $value = ConvertFrom-RegistryData -Data $Entry -Kind 'DWord' }
    return [PSCustomObject]@{
      Legacy      = $true
      Exists      = ($null -ne $Entry)
      Value       = $value
      Kind        = $PolicyMeta.ValueKind
      Path        = $PolicyMeta.Path
      Property    = $PolicyMeta.Property
      CreatedKeys = @()
    }
  }

  $path = "$(Get-PropertyValue $Entry 'Path')"
  $property = "$(Get-PropertyValue $Entry 'Property')"
  if (-not $path -or -not $property) { throw "La copia de respaldo no indica la ruta o la propiedad del registro." }
  $fields = ConvertFrom-RegistryEntryValue -Entry $Entry -Path $path
  return [PSCustomObject]@{
    Legacy      = $false
    Exists      = $fields.Exists
    Value       = $fields.Value
    Kind        = $fields.Kind
    Path        = $path
    Property    = $property
    CreatedKeys = $fields.CreatedKeys
  }
}

# True if a backup entry was taken for the same registry value that the policy defines now. Entries of 2.0.0 do not
# record it and are accepted. If the definition changed, restoring would write to a value that was never saved
function Test-RegistryBackupDefinition {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Entry,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )
  $isEntry = ($Entry -is [System.Collections.IDictionary] -or $Entry -is [PSCustomObject]) -and "$(Get-PropertyValue $Entry 'WinEnsBackupEntry')" -eq '3'
  if (-not $isEntry) { return $true }
  $samePath = (ConvertTo-NormalizedRegistryPath "$(Get-PropertyValue $Entry 'Path')") -ieq (ConvertTo-NormalizedRegistryPath $PolicyMeta.Path)
  $sameProperty = "$(Get-PropertyValue $Entry 'Property')" -ieq "$($PolicyMeta.Property)"
  return ($samePath -and $sameProperty)
}

# Reason reported when the definition of a policy changed since its backup was taken
function Get-RegistryDefinitionChangedReason {
  return 'La definición de la política ha cambiado desde la copia de respaldo (ruta o propiedad del registro distinta), por lo que no se restaurará automáticamente. Revisa el valor original en la copia y restáuralo manualmente si es necesario.'
}

# True if the kind of a value read from the registry is the one declared by the policy. A missing value or a kind that
# is not known (a reader that does not report it) is not checked here. The legal notice texts (NotEmpty) accept any
# text kind: the security template declares the text as REG_MULTI_SZ while the policy writes REG_SZ
function Test-RegistryValueKindMatch {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter()]
    [AllowNull()]
    [string]$Kind
  )
  if (-not $Kind) { return $true }
  if ((Get-PropertyValue $PolicyMeta 'ComparisonMethod') -eq 'NotEmpty') { return $true }
  if ($null -eq (Get-PropertyValue $PolicyMeta 'ExpectedValue')) { return $true }
  return ($Kind -eq $PolicyMeta.ValueKind)
}

# Text shown in the "Current" column when the value has the wrong kind (for example, a REG_DWORD 1 where the policy
# expects the REG_SZ '1'), so that the row does not look compliant
function Format-RegistryKindMismatch {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value,
    [Parameter(Mandatory = $true)]
    [string]$Kind,
    [Parameter(Mandatory = $true)]
    [string]$ExpectedKind
  )
  $text = if ($Value -is [System.Array]) { $Value -join ',' } else { "$Value" }
  return "$text ($(Get-RegistryValueKindLabel $Kind), se esperaba $(Get-RegistryValueKindLabel $ExpectedKind))"
}

# Value that the Set action writes. For 'Subset' it keeps the elements of the current list that are allowed (the
# expected list if the value does not exist); for the other methods it is the expected value
function Get-RegistryPolicyTargetValue {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter()]
    [AllowNull()]
    [object]$CurrentValue
  )
  $expected = Get-PropertyValue $PolicyMeta 'ExpectedValue'
  if ((Get-PropertyValue $PolicyMeta 'ComparisonMethod') -ne 'Subset' -or $null -eq $CurrentValue) {
    if ($expected -is [System.Array]) { return , $expected }
    return $expected
  }
  $allowed = ConvertTo-RegistryNormalizedSet -Source $expected
  $tokens = Get-PolicyValueToken -Source $CurrentValue
  $kept = New-Object System.Collections.Generic.List[string]
  foreach ($token in $tokens) {
    # -contains compares strings case-insensitively; repeated elements are written once
    if ($allowed -contains $token -and -not ($kept -contains $token)) { $kept.Add($token) }
  }
  return , [string[]]$kept.ToArray()
}

# True if a value and its kind match a normalized backup entry. A missing value and an empty list are different:
# restoring removes the value that applying the profile created. Lists of the set methods are compared as sets
function Test-RegistryEntryMatch {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter()]
    [AllowNull()]
    [object]$CurrentValue,
    [Parameter()]
    [AllowNull()]
    [string]$CurrentKind,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$Entry
  )
  if (-not $Entry.Exists) { return ($null -eq $CurrentValue) }
  if ($null -eq $CurrentValue) { return $false }
  # A REG_SZ '1' and a REG_DWORD 1 compare equal as values: the kind must be restored too
  if ($CurrentKind -and $Entry.Kind -and $CurrentKind -ne $Entry.Kind) { return $false }
  if ((Get-PropertyValue $PolicyMeta 'ComparisonMethod') -in @('ExactSet', 'Subset')) {
    $currentSet = ConvertTo-RegistryNormalizedSet -Source $CurrentValue
    $backupSet = ConvertTo-RegistryNormalizedSet -Source $Entry.Value
    return (-not (Compare-Object -ReferenceObject $currentSet -DifferenceObject $backupSet))
  }
  return (Test-PolicyValueEqual -Current $CurrentValue -Expected $Entry.Value)
}

# True if the current value of a registry policy matches the value saved in the backup (a value of 2.0.0 or an entry of
# format 3). Throws if the backup entry is not valid
function Test-RegistryRestoreMatch {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter()]
    [AllowNull()]
    [object]$BackupValue
  )
  $entry = ConvertFrom-RegistryBackupEntry -Entry $BackupValue -PolicyMeta $PolicyMeta
  return (Test-RegistryEntryMatch -PolicyMeta $PolicyMeta -CurrentValue $PolicyMeta.CurrentValue -CurrentKind (Get-PropertyValue $PolicyMeta 'CurrentValueKind') -Entry $entry)
}

# Builds the backup entry (format 3) of a machine registry policy from the state read by Initialize. CreatedKeys are the
# keys that did not exist: the Set action creates them, and restoring removes them again if they are left empty. They
# are recorded here because the backup file can only be written during the Backup action
function New-RegistryBackupEntry {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )
  $exists = $null -ne $PolicyMeta.CurrentValue
  $kind = Get-PropertyValue $PolicyMeta 'CurrentValueKind'
  if (-not $exists -or -not $kind) { $kind = $PolicyMeta.ValueKind }
  $missingKeys = Get-PropertyValue $PolicyMeta 'MissingKeys'
  $createdKeys = [string[]]@($missingKeys | Where-Object { $_ })
  return [ordered]@{
    WinEnsBackupEntry = 3
    Path              = $PolicyMeta.Path
    Property          = $PolicyMeta.Property
    Exists            = $exists
    Value             = $PolicyMeta.CurrentValue
    Kind              = "$kind"
    CreatedKeys       = $createdKeys
  }
}

# Warning for the event log size policies: a group policy (HKLM\SOFTWARE\Policies\Microsoft\Windows\EventLog\<log>,
# MaxSize in KB) takes precedence over the value that the policy checks and adjusts. Returns $null if there is none
function Get-RegistryPolicyOverrideWarning {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )
  if ("$($PolicyMeta.Property)" -ne 'MaxSize') { return $null }
  $normalized = ConvertTo-NormalizedRegistryPath $PolicyMeta.Path
  if ($normalized -notmatch '^HKLM:\\SYSTEM\\CurrentControlSet\\Services\\EventLog\\(?<log>Application|Security|System)$') { return $null }
  $log = $Matches['log']
  $policyPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\EventLog\$log"
  try {
    $read = Get-RegistryValueInfo -Path $policyPath -Property 'MaxSize'
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    return $null
  }
  if (-not (Get-PropertyValue $read 'Exists')) { return $null }
  $kilobytes = ConvertTo-PolicyNumber (Get-PropertyValue $read 'Value')
  $complies = $false
  if ($null -ne $kilobytes) {
    try { $complies = [bool](Test-PolicyCompliance -PolicyMeta $PolicyMeta -Value ($kilobytes * 1024)) } catch { if (Test-WinEnsExit $_) { throw }; $complies = $false }
  }
  $text = "Una directiva de grupo fija el tamaño máximo del registro '$log' en $kilobytes KB ($policyPath\MaxSize) y tiene prioridad sobre el valor que comprueba y ajusta esta política"
  if ($complies) { return "$text. El valor de la directiva cumple con el perfil." }
  return "$text. El valor de la directiva no cumple con el perfil: revisa la directiva de grupo."
}

# Whether a machine registry policy needs its key to exist (RequireExistingKey) and the key, or one of its parents, does
# not exist (MissingKeys, read by Initialize). Such a policy never creates the key: it has no effect on this computer
function Test-RegistryRequiredKeyMissing {
  param(
    [Parameter(Mandatory = $true)]
    [object]$PolicyMeta
  )
  if ((Get-PropertyValue $PolicyMeta 'RequireExistingKey') -ne $true) { return $false }
  # Assigned first: @() around Get-PropertyValue would wrap the returned list in another array
  $missingKeys = Get-PropertyValue $PolicyMeta 'MissingKeys'
  return (@($missingKeys | Where-Object { $_ }).Count -gt 0)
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

  $prefix = "[$GroupName] [$($PolicyInfo.Name)]"

  switch ($Action) {
    "Initialize" {
      # Get the current registry value, its kind and the keys of its path that do not exist
      try {
        $read = Get-RegistryValueInfo -Path $PolicyMeta.Path -Property $PolicyMeta.Property
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Show-Warning -Message "$prefix No se ha podido leer el valor del registro: $_" -NoConsole
        $read = [PSCustomObject]@{ Exists = $false; Value = $null; Kind = $null; MissingKeys = @() }
      }
      $value = Get-PropertyValue $read 'Value'
      $exists = [bool](Get-PropertyValue $read 'Exists' -Default ($null -ne $value))
      if ($exists -and $null -eq $value) {
        if ($PolicyMeta.ValueKind -eq "MultiString") { $value = [string[]]@() }
        elseif ($PolicyMeta.ValueKind -eq "String") { $value = "" }
      }
      if (-not $exists) { $value = $null }
      $PolicyMeta.CurrentValue = $value
      $kind = if ($exists) { Get-PropertyValue $read 'Kind' } else { $null }
      $missingKeys = Get-PropertyValue $read 'MissingKeys'
      $PolicyMeta | Add-Member -NotePropertyName CurrentValueKind -NotePropertyValue $kind -Force
      $PolicyMeta | Add-Member -NotePropertyName MissingKeys -NotePropertyValue ([string[]]@($missingKeys | Where-Object { $_ })) -Force
      # A policy that needs its key (RequireExistingKey) has no effect while the key does not exist (for example, the
      # per-user template of a service that is not installed). A reason that the policy already has is kept
      if ((Test-RegistryRequiredKeyMissing -PolicyMeta $PolicyMeta) -and -not (Get-PropertyValue $PolicyMeta 'NotApplicable')) {
        $PolicyMeta | Add-Member -NotePropertyName NotApplicable -NotePropertyValue "No existe la clave $($PolicyMeta.Path)" -Force
      }

      # Validate current value (and its kind) against policy
      $PolicyMeta.IsValid = $false
      try {
        $PolicyMeta.IsValid = [bool](Test-PolicyCompliance -PolicyMeta $PolicyMeta -Value $PolicyMeta.CurrentValue) -and (Test-RegistryValueKindMatch -PolicyMeta $PolicyMeta -Kind $kind)
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Exit-WithError "$prefix $_"
        return
      }
      $PolicyMeta.Initialized = $true
    }
    "Test" {
      $shownValue = $PolicyMeta.CurrentValue
      $kind = Get-PropertyValue $PolicyMeta 'CurrentValueKind'
      if (-not (Test-RegistryValueKindMatch -PolicyMeta $PolicyMeta -Kind $kind)) {
        $shownValue = Format-RegistryKindMismatch -Value $PolicyMeta.CurrentValue -Kind $kind -ExpectedKind $PolicyMeta.ValueKind
      }
      Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $PolicyMeta.ExpectedValue -CurrentValue $shownValue -ValidValue:$PolicyMeta.IsValid -PolicyMeta $PolicyMeta
      $override = Get-RegistryPolicyOverrideWarning -PolicyMeta $PolicyMeta
      if ($override) { Show-Warning -Message "$prefix $override" }
    }
    "Backup" {
      # Take a backup
      Show-Info -Message "$prefix Creando copia de respaldo..." -NoConsole
      $Backup[$PolicyInfo.Name] = New-RegistryBackupEntry -PolicyMeta $PolicyMeta
      Save-Backup -GroupName $GroupName -PolicyName $PolicyInfo.Name
    }
    "Set" {
      if ($PolicyMeta.IsValid) {
        Show-Info -Message "$prefix La política ya cumplía con el perfil."
      }
      else {
        # Apply the policy
        Show-Info -Message "$prefix Ajustando política..." -NoConsole
        try {
          $targetValue = Get-RegistryPolicyTargetValue -PolicyMeta $PolicyMeta -CurrentValue $PolicyMeta.CurrentValue
          if ($null -eq $targetValue) {
            if ($null -ne $PolicyMeta.CurrentValue) {
              Show-Info -Message "$prefix Se eliminará la propiedad del registro." -NoConsole
              Set-RegistryPolicyValue -Path $PolicyMeta.Path -Property $PolicyMeta.Property -Value $null -ValueKind $PolicyMeta.ValueKind
            }
            else {
              Show-Info -Message "$prefix La propiedad '$($PolicyMeta.Property)' ya estaba eliminada, por lo que no se ha realizado ninguna acción." -NoConsole
            }
          }
          elseif (Test-RegistryRequiredKeyMissing -PolicyMeta $PolicyMeta) {
            # The key is never created for a policy that needs it to exist
            Show-Warning -Message "$prefix No existe la clave '$($PolicyMeta.Path)' y la política no la crea, por lo que no se ha realizado ninguna acción."
            return
          }
          else {
            # Assigned first: @() around Get-PropertyValue would wrap the returned list in another array
            $missingKeys = Get-PropertyValue $PolicyMeta 'MissingKeys'
            if (@($missingKeys | Where-Object { $_ }).Count -gt 0) {
              Show-Info -Message "La ruta de registro '$($PolicyMeta.Path)' no existe. Creándola..." -NoConsole
            }
            Set-RegistryPolicyValue -Path $PolicyMeta.Path -Property $PolicyMeta.Property -Value $targetValue -ValueKind $PolicyMeta.ValueKind
          }
          Show-Success "$prefix Política ajustada correctamente."
        }
        catch {
          if (Test-WinEnsExit $_) { throw }
          Exit-WithError "$prefix No se ha podido ajustar la política: $_"
          return
        }
        $override = Get-RegistryPolicyOverrideWarning -PolicyMeta $PolicyMeta
        if ($override) { Show-Warning -Message "$prefix $override" }
      }
    }
    "Restore" {
      try {
        $entry = ConvertFrom-RegistryBackupEntry -Entry $Backup[$PolicyInfo.Name] -PolicyMeta $PolicyMeta
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Exit-WithError "$prefix No se ha podido restaurar la copia de respaldo: $_"
        return
      }
      if (-not (Test-RegistryBackupDefinition -Entry $Backup[$PolicyInfo.Name] -PolicyMeta $PolicyMeta)) {
        $reason = Get-RegistryDefinitionChangedReason
        Show-Warning -Message "$prefix $reason"
        Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason $reason
        return
      }
      if (Test-RegistryEntryMatch -PolicyMeta $PolicyMeta -CurrentValue $PolicyMeta.CurrentValue -CurrentKind (Get-PropertyValue $PolicyMeta 'CurrentValueKind') -Entry $entry) {
        Show-Info -Message "$prefix La política ya tenía el valor original. No se realizará ninguna acción."
        return
      }
      if ($entry.Exists -and (Test-RegistryRequiredKeyMissing -PolicyMeta $PolicyMeta)) {
        # Writing the value back would create a key that no longer exists (the component was removed)
        Show-Warning -Message "$prefix No existe la clave '$($PolicyMeta.Path)' y la política no la crea, por lo que no se restaurará el valor de la copia."
        return
      }
      Show-Info -Message "$prefix Restaurando copia de respaldo..." -NoConsole
      try {
        Register-AppliedChange
        if (-not $entry.Exists) {
          Show-Info -Message "$prefix Se eliminará la propiedad del registro." -NoConsole
          Set-RegistryPolicyValue -Path $PolicyMeta.Path -Property $PolicyMeta.Property -Value $null -ValueKind $entry.Kind -RemoveKeys $entry.CreatedKeys
        }
        else {
          Set-RegistryPolicyValue -Path $PolicyMeta.Path -Property $PolicyMeta.Property -Value $entry.Value -ValueKind $entry.Kind
        }
        Show-Success "$prefix Copia de respaldo restaurada."
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Exit-WithError "$prefix No se ha podido restaurar la copia de respaldo: $_"
        return
      }
    }
    "RestorePending" {
      try {
        $entry = ConvertFrom-RegistryBackupEntry -Entry $Backup[$PolicyInfo.Name] -PolicyMeta $PolicyMeta
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        # The restore reports the error
        Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $true
        return
      }
      if (-not (Test-RegistryBackupDefinition -Entry $Backup[$PolicyInfo.Name] -PolicyMeta $PolicyMeta)) {
        $reason = Get-RegistryDefinitionChangedReason
        Show-Warning -Message "$prefix $reason"
        Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $true -Unavailable -Reason $reason
        return
      }
      if ($entry.Exists -and (Test-RegistryRequiredKeyMissing -PolicyMeta $PolicyMeta)) {
        # The value cannot be written back without creating the key, which this policy never does: nothing is pending
        # and there is no manual action, but the policy is reported as skipped, not as restored
        Show-Info -Message "$prefix No existe la clave '$($PolicyMeta.Path)' y la política no la crea, por lo que no se restaurará el valor de la copia."
        $PolicyMeta | Add-Member -NotePropertyName RestorePending -NotePropertyValue $false -Force
        $PolicyMeta | Add-Member -NotePropertyName RestoreUnavailable -NotePropertyValue $true -Force
        return
      }
      $isMatch = Test-RegistryEntryMatch -PolicyMeta $PolicyMeta -CurrentValue $PolicyMeta.CurrentValue -CurrentKind (Get-PropertyValue $PolicyMeta 'CurrentValueKind') -Entry $entry
      Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending (-not $isMatch)
    }
    "Assert" {
      Invoke-RegistryPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Initialize"
      switch (Get-PropertyValue $script:Info 'Action') {
        "Set" {
          if (-not $PolicyMeta.IsValid) {
            $script:AnyPolicyNotValidated = $true
            Show-Warning -Message "$prefix La política se encuentra desajustada. Reintentando..."
            Invoke-RegistryPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Set"
          }
        }
        "Restore" {
          # An entry that is not valid or that was taken for another definition was already reported by the restore:
          # retrying would not help
          try {
            $entry = ConvertFrom-RegistryBackupEntry -Entry $Backup[$PolicyInfo.Name] -PolicyMeta $PolicyMeta
          }
          catch {
            if (Test-WinEnsExit $_) { throw }
            return
          }
          if (-not (Test-RegistryBackupDefinition -Entry $Backup[$PolicyInfo.Name] -PolicyMeta $PolicyMeta)) { return }
          $isValid = Test-RegistryEntryMatch -PolicyMeta $PolicyMeta -CurrentValue $PolicyMeta.CurrentValue -CurrentKind (Get-PropertyValue $PolicyMeta 'CurrentValueKind') -Entry $entry
          if (-not $isValid) {
            $script:AnyPolicyNotValidated = $true
            Show-Warning -Message "$prefix La política no tiene el valor original. Reintentando..."
            Invoke-RegistryPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Restore"
          }
        }
      }
    }
    Default {
      Exit-WithError "$prefix Acción '$($Action)' no soportada."
      return
    }
  }
}
