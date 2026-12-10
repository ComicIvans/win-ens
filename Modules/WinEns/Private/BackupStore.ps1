###############################################################################
# BackupStore.ps1
# Metadatos, integridad y selección de las copias de seguridad.
#
# Cada copia es una carpeta Backups\<MachineId>\<marca de tiempo>_<perfil> con un
# archivo JSON por grupo (<grupo>.json) y un archivo de metadatos (_metadata.json).
# Las copias anteriores a este formato no tienen metadatos y siguen siendo válidas.
#
# Each policy entry of a group file is either the plain value (format 2 and earlier, still read) or, from format 3,
# a self-describing entry: @{ WinEnsBackupEntry = 3; Value; Exists (bool); type fields }, where the type fields are
# Path, Property, Kind (RegistryValueKind name) and CreatedKeys (Registry and UserRegistry), Area, Property and Raw
# (Security), and ServiceName, StartType (Automatic, Manual, Disabled, or Boot/System as found) and Delayed (bool)
# (Service). From 3.0.0 also: Path with Value = the full SDDL of the object or $null (FileSecurity), Value = the list of
# { Scope (Provisioned, Installed, Capability, Feature); Name; FullName } of the components that were present
# (WindowsComponent), and SubcategoryGuid with Value = 0..3 (AuditSubcategory). Per-user
# registry entries (Format = 'PerUser') hold one entry per profile in Profiles.
###############################################################################

# Constants of the backup format (they are not execution state, so Reset-WinEnsState does not declare them)
$script:BackupMetadataFileName = '_metadata.json'
$script:BackupFormatVersion = 3
$script:BackupEntryVersion = 3
$script:BackupTimestampFormat = 'yyyy-MM-dd_HH-mm-ss'
# A copy whose time is later than now plus this margin is not selected by RestoreLast. The margin covers the hour
# that local times go back when daylight saving time ends
$script:BackupFutureMargin = [TimeSpan]::FromMinutes(90)

# Checks a profile, group or policy name. Names read from backups are used to build paths of scripts
# that run as administrator, so only plain names are accepted (no separators, dots or other characters)
function Test-SafeName {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Name
  )
  return ($Name -is [string] -and $Name -cmatch '\A[A-Za-z0-9_-]{1,128}\z')
}

# Returns the group files of a backup folder (every *.json except the metadata file)
function Get-BackupGroupFiles {
  param(
    [Parameter(Mandatory = $true)]
    [string]$FolderPath
  )
  if (-not (Test-Path -LiteralPath $FolderPath -PathType Container)) { return @() }
  return @(Get-ChildItem -LiteralPath $FolderPath -File -Filter '*.json' | Where-Object { $_.Name -ne $Script:BackupMetadataFileName } | Sort-Object Name)
}

# Reads a group file of a backup. Throws if it cannot be read (locked, access denied...), is empty or is not a JSON object
function Read-BackupGroupFile {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path
  )
  $content = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
  if ($content -isnot [System.Management.Automation.PSCustomObject]) {
    throw "El archivo '$Path' está vacío o no contiene un objeto JSON."
  }
  return $content
}

# Whether a policy entry of a backup is a self-describing entry (format 3), as opposed to a plain value
function Test-BackupEntryWrapper {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Entry
  )
  return (($Entry -is [System.Collections.IDictionary] -or $Entry -is [System.Management.Automation.PSCustomObject]) -and (Test-HasProperty $Entry 'WinEnsBackupEntry'))
}

# Value stored in a policy entry of a backup: the Value of a self-describing entry, or the entry itself (plain value)
function Get-BackupEntryValue {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Entry
  )
  if (Test-BackupEntryWrapper $Entry) {
    $value = Get-PropertyValue $Entry 'Value'
  }
  else {
    $value = $Entry
  }
  # An array of one element is returned as it is, not unrolled
  if ($value -is [System.Array]) { return , $value }
  return $value
}

# Problems of the structure of a policy entry of a backup (empty when it is valid). Plain values (previous format)
# cannot be checked here: each policy checks them when restoring. Per-user registry entries are checked per profile
function Get-BackupEntryProblems {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Entry
  )

  $problems = New-Object System.Collections.Generic.List[string]
  $isObject = $Entry -is [System.Collections.IDictionary] -or $Entry -is [System.Management.Automation.PSCustomObject]
  if (-not $isObject) { return , $problems.ToArray() }

  $isWrapper = Test-BackupEntryWrapper $Entry
  # Per-user registry entry of format 3 (Policy.UserRegistry): { WinEnsBackupEntry = 3; Format = 'PerUser'; Path;
  # Property; Profiles = { <id> = { Value; Exists; Kind; CreatedKeys } } }. It has no Value or Exists of its own: they
  # are checked profile by profile
  $isPerUserEntry = $isWrapper -and "$(Get-PropertyValue $Entry 'Format')" -eq 'PerUser'
  if ($isWrapper) {
    $version = Get-PropertyValue $Entry 'WinEnsBackupEntry'
    $isNumber = $null -ne $version -and $version -isnot [bool] -and $version -is [ValueType]
    if (-not $isNumber -or $version -ne $script:BackupEntryVersion) {
      $problems.Add("la versión de la entrada ('$version') no es compatible con esta versión de la herramienta")
      return , $problems.ToArray()
    }
    if (-not $isPerUserEntry -and -not (Test-HasProperty $Entry 'Value')) {
      $problems.Add("falta el campo 'Value'")
    }
    if (-not $isPerUserEntry -and (Get-PropertyValue $Entry 'Exists') -isnot [bool]) {
      $problems.Add("el campo 'Exists' debe ser verdadero o falso")
    }
    foreach ($name in @('Path', 'Property', 'Area', 'Raw', 'ServiceName')) {
      $fieldValue = Get-PropertyValue $Entry $name
      if ($null -ne $fieldValue -and $fieldValue -isnot [string]) {
        $problems.Add("el campo '$name' debe ser un texto")
      }
    }
    $kind = Get-PropertyValue $Entry 'Kind'
    # A registry value type, or the kind of a Windows component (WindowsComponent)
    $validKinds = @([Enum]::GetNames([Microsoft.Win32.RegistryValueKind])) + @('AppxPackage', 'Capability', 'OptionalFeature')
    if ($null -ne $kind -and ($kind -isnot [string] -or $validKinds -notcontains $kind)) {
      $problems.Add("el tipo de valor de registro '$kind' no es válido")
    }
    # Audit subcategory (AuditSubcategory): { WinEnsBackupEntry; Exists; Value = 0..3; SubcategoryGuid }
    if (Test-HasProperty $Entry 'SubcategoryGuid') {
      $guid = Get-PropertyValue $Entry 'SubcategoryGuid'
      if ($guid -isnot [string] -or $guid -notmatch '\A\{[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}\}\z') {
        $problems.Add("el campo 'SubcategoryGuid' debe ser el GUID de una subcategoría de auditoría entre llaves")
      }
      $auditValue = Get-PropertyValue $Entry 'Value'
      $isAuditNumber = $auditValue -is [ValueType] -and $auditValue -isnot [bool] -and "$auditValue" -match '\A[0-3]\z'
      if ((Get-PropertyValue $Entry 'Exists') -eq $true -and -not $isAuditNumber) {
        $problems.Add("el valor de una subcategoría de auditoría debe ser un número del 0 al 3")
      }
    }
    # Windows components (WindowsComponent): Value is the list of { Scope; Name; FullName } that were present. After
    # the JSON round trip an empty list may be $null and a list of one item a single object
    $componentItems = Get-PropertyValue $Entry 'Value'
    if ($null -ne $componentItems -and $componentItems -isnot [string] -and $componentItems -isnot [System.Collections.IDictionary] -and
      $componentItems -isnot [System.Management.Automation.PSCustomObject] -and $componentItems -is [System.Collections.IEnumerable]) {
      foreach ($item in $componentItems) {
        $isItemObject = $item -is [System.Collections.IDictionary] -or $item -is [System.Management.Automation.PSCustomObject]
        if (-not $isItemObject -or -not (Test-HasProperty $item 'Scope')) { continue }
        $scope = Get-PropertyValue $item 'Scope'
        if ($scope -isnot [string] -or @('Provisioned', 'Installed', 'Capability', 'Feature') -cnotcontains $scope) {
          $problems.Add("el ámbito de componente '$scope' no es válido")
        }
        $itemName = Get-PropertyValue $item 'Name'
        if ($itemName -isnot [string] -or [string]::IsNullOrWhiteSpace($itemName)) {
          $problems.Add("los componentes de la copia deben tener un nombre ('Name')")
        }
      }
    }
    $startType = Get-PropertyValue $Entry 'StartType'
    # Boot and System are not set by any policy, but a backup records the start type the service had
    if ($null -ne $startType -and ($startType -isnot [string] -or @('Boot', 'System', 'Automatic', 'Manual', 'Disabled') -notcontains $startType)) {
      $problems.Add("el tipo de inicio '$startType' no es válido")
    }
    $delayed = Get-PropertyValue $Entry 'Delayed'
    if ($null -ne $delayed -and $delayed -isnot [bool]) {
      $problems.Add("el campo 'Delayed' debe ser verdadero o falso")
    }
    $createdKeys = Get-PropertyValue $Entry 'CreatedKeys'
    if ($null -ne $createdKeys) {
      # Assigned in each branch: assigning the result of an 'if' would turn an empty list into $null
      $isKeyList = $createdKeys -is [string] -or ($createdKeys -is [System.Collections.IEnumerable] -and $createdKeys -isnot [System.Collections.IDictionary])
      if (-not $isKeyList -or @(@($createdKeys) | Where-Object { $_ -isnot [string] -or [string]::IsNullOrWhiteSpace($_) }).Count -gt 0) {
        $problems.Add("el campo 'CreatedKeys' debe ser una lista de rutas del registro")
      }
    }
  }

  # Per-user registry entry: one value or entry per profile. Entries of version 2.x ({ Format = 'PerUser'; Profiles })
  # hold plain values; a self-describing entry may also hold that structure inside its Value
  $perUser = if ($isWrapper -and -not $isPerUserEntry) { Get-PropertyValue $Entry 'Value' } else { $Entry }
  $isPerUserObject = $perUser -is [System.Collections.IDictionary] -or $perUser -is [System.Management.Automation.PSCustomObject]
  if ($isPerUserObject -and "$(Get-PropertyValue $perUser 'Format')" -eq 'PerUser') {
    $profiles = Get-PropertyValue $perUser 'Profiles'
    $isProfilesObject = $profiles -is [System.Collections.IDictionary] -or $profiles -is [System.Management.Automation.PSCustomObject]
    if ($isPerUserEntry -and -not $isProfilesObject) {
      $problems.Add("el campo 'Profiles' debe contener los perfiles de usuario")
    }
    $pairs = @(
      if ($profiles -is [System.Collections.IDictionary]) { $profiles.Keys | ForEach-Object { [PSCustomObject]@{ Name = "$_"; Value = $profiles[$_] } } }
      elseif ($profiles -is [System.Management.Automation.PSCustomObject]) { $profiles.PSObject.Properties | ForEach-Object { [PSCustomObject]@{ Name = $_.Name; Value = $_.Value } } }
    )
    foreach ($pair in $pairs) {
      $profileEntry = $pair.Value
      if ($isPerUserEntry) {
        # The entry of each profile has the fields of a self-describing entry without its marker
        if ($profileEntry -isnot [System.Collections.IDictionary] -and $profileEntry -isnot [System.Management.Automation.PSCustomObject]) {
          $problems.Add("perfil '$($pair.Name)': la entrada no tiene el formato esperado")
          continue
        }
        $copy = [ordered]@{}
        if ($profileEntry -is [System.Collections.IDictionary]) { foreach ($key in @($profileEntry.Keys)) { $copy["$key"] = $profileEntry[$key] } }
        else { foreach ($property in $profileEntry.PSObject.Properties) { $copy[$property.Name] = $property.Value } }
        if (-not $copy.Contains('WinEnsBackupEntry')) { $copy['WinEnsBackupEntry'] = $script:BackupEntryVersion }
        $profileEntry = $copy
      }
      foreach ($problem in (Get-BackupEntryProblems -Entry $profileEntry)) {
        $problems.Add("perfil '$($pair.Name)': $problem")
      }
    }
  }
  return , $problems.ToArray()
}

# Problems of the entries of a group file read with Read-BackupGroupFile (or of the same content as a dictionary):
# one text per policy whose entry is not valid
function Get-BackupGroupProblems {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Content
  )
  $pairs = @(
    if ($Content -is [System.Collections.IDictionary]) { $Content.Keys | ForEach-Object { [PSCustomObject]@{ Name = "$_"; Value = $Content[$_] } } }
    elseif ($Content -is [System.Management.Automation.PSCustomObject]) { $Content.PSObject.Properties | ForEach-Object { [PSCustomObject]@{ Name = $_.Name; Value = $_.Value } } }
  )
  $problems = foreach ($pair in $pairs) {
    # Assigned before @(): the function returns its list as one object, and @() around the call would count it as one
    $entryProblems = Get-BackupEntryProblems -Entry $pair.Value
    if (@($entryProblems).Count -gt 0) {
      "La entrada de la política '$($pair.Name)' no es válida: $($entryProblems -join '; ')."
    }
  }
  # Without problems the loop assigns $null: it is filtered out, so that an empty array is returned
  return , @($problems | Where-Object { $_ })
}

# Reads the metadata of a backup. Returns $null for backups without metadata (previous format) and throws if it is not valid
function Read-BackupMetadata {
  param(
    [Parameter(Mandatory = $true)]
    [string]$FolderPath
  )
  $path = Join-Path $FolderPath $Script:BackupMetadataFileName
  if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $null }
  try {
    $metadata = ConvertTo-HashtableRecursive (Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json)
  }
  catch {
    throw "El archivo de metadatos de la copia '$FolderPath' no es válido: $_"
  }
  if ($metadata -isnot [System.Collections.IDictionary]) {
    throw "El archivo de metadatos de la copia '$FolderPath' no es válido."
  }
  return $metadata
}

# Writes the metadata of a backup
function Save-BackupMetadata {
  param(
    [Parameter(Mandatory = $true)]
    [string]$FolderPath,
    [Parameter(Mandatory = $true)]
    [System.Collections.IDictionary]$Metadata
  )
  $path = Join-Path $FolderPath $Script:BackupMetadataFileName
  $json = $Metadata | ConvertTo-Json -Depth 10
  [System.IO.File]::WriteAllText($path, $json, [System.Text.UTF8Encoding]::new($false))
}

# Name of this computer: the one recorded in the run information, or the one of the environment
function Get-BackupComputerName {
  $name = Get-PropertyValue $script:Info 'ComputerName'
  if ($name) { return "$name" }
  return "$env:COMPUTERNAME"
}

# Creates the metadata object of a new backup
function New-BackupMetadata {
  param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Set', 'PreRestore')]
    [string]$Kind,
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter()]
    [string]$SourceBackup
  )
  # The operator recorded in the run information, or the account that runs the tool
  $operator = Get-PropertyValue $script:Info 'Operator'
  $operatorName = Get-PropertyValue $operator 'Name'
  $operatorSid = Get-PropertyValue $operator 'Sid'
  if (-not $operatorName -or -not $operatorSid) {
    $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
    $operatorName = $identity.Name
    $operatorSid = $identity.User.Value
  }
  return [ordered]@{
    FormatVersion = $Script:BackupFormatVersion
    ToolVersion   = Get-WinEnsVersion
    Kind          = $Kind
    ProfileName   = $ProfileName
    Timestamp     = Get-PropertyValue $script:Info 'Timestamp'
    MachineId     = Get-PropertyValue $script:Info 'MachineId'
    ComputerName  = Get-BackupComputerName
    Operator      = [ordered]@{ Name = "$operatorName"; Sid = "$operatorSid" }
    SourceBackup  = $(if ($SourceBackup) { $SourceBackup } else { $null })
    Complete      = $false
    Groups        = @()
  }
}

# Records the group files of a finished backup with their policies and SHA-256 hashes, and marks it as complete.
# The hashes detect corrupted or manually edited files; they are not a signature (the folder ACL protects the backups)
function Complete-BackupMetadata {
  param(
    [Parameter(Mandatory = $true)]
    [string]$FolderPath,
    [Parameter(Mandatory = $true)]
    [System.Collections.IDictionary]$Metadata,
    [Parameter()]
    [string[]]$GroupOrder = @()
  )

  $files = Get-BackupGroupFiles -FolderPath $FolderPath
  $ordered = @($GroupOrder | ForEach-Object { $name = $_; $files | Where-Object { $_.BaseName -eq $name } }) +
  @($files | Where-Object { $_.BaseName -notin $GroupOrder })

  $groups = foreach ($file in $ordered) {
    $content = Read-BackupGroupFile -Path $file.FullName
    [ordered]@{
      Name     = $file.BaseName
      Policies = @(if ($content) { $content.PSObject.Properties | ForEach-Object { $_.Name } })
      Sha256   = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
    }
  }
  $Metadata.Groups = @($groups)
  $Metadata.Complete = $true
  Save-BackupMetadata -FolderPath $FolderPath -Metadata $Metadata
}

# Removes a backup folder that does not contain any group file (only metadata or nothing at all)
function Remove-EmptyBackupFolder {
  param(
    [Parameter()]
    [string]$FolderPath
  )
  if (-not $FolderPath -or -not (Test-Path -LiteralPath $FolderPath -PathType Container)) { return }
  if (@(Get-BackupGroupFiles -FolderPath $FolderPath).Count -eq 0) {
    Remove-Item -LiteralPath $FolderPath -Recurse -Force -ErrorAction SilentlyContinue
  }
}

# Local time at which a backup was taken: the Timestamp of its metadata or, without it, the prefix of the folder
# name. $null when neither is a valid time
function Get-BackupTime {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Metadata,
    [Parameter()]
    [string]$FolderName = ''
  )
  $candidates = @("$(Get-PropertyValue $Metadata 'Timestamp')")
  if ($FolderName -match '\A(\d{4}-\d{2}-\d{2}_\d{2}-\d{2}-\d{2})') { $candidates += $Matches[1] }
  foreach ($text in $candidates) {
    $time = [DateTime]::MinValue
    if ($text -and [DateTime]::TryParseExact($text, $script:BackupTimestampFormat, [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$time)) {
      return $time
    }
  }
  return $null
}

# Returns a summary of a backup folder: kind, profile, number of policies and whether it has metadata
function Get-BackupSummary {
  param(
    [Parameter(Mandatory = $true)]
    [System.IO.DirectoryInfo]$Folder
  )

  $metadata = $null
  $metadataError = $null
  try { $metadata = Read-BackupMetadata -FolderPath $Folder.FullName } catch { $metadataError = "$_" }

  $profileName = $null
  if ($metadata -and (Test-SafeName $metadata['ProfileName'])) {
    $profileName = $metadata['ProfileName']
  }
  elseif ($Folder.Name -match '^\d{4}-\d{2}-\d{2}_\d{2}-\d{2}-\d{2}_(.+)$' -and (Test-SafeName $Matches[1])) {
    $profileName = $Matches[1]
  }

  $policyCount = 0
  $readErrors = 0
  foreach ($file in Get-BackupGroupFiles -FolderPath $Folder.FullName) {
    try {
      $content = Read-BackupGroupFile -Path $file.FullName
      $policyCount += @($content.PSObject.Properties).Count
    }
    catch {
      $readErrors++
      Write-Verbose "No se ha podido leer $($file.FullName): $_"
    }
  }

  $operator = if ($metadata) { $metadata['Operator'] } else { $null }
  return [PSCustomObject]@{
    Name          = $Folder.Name
    FullName      = $Folder.FullName
    ProfileName   = $profileName
    Kind          = $(if ($metadata -and $metadata['Kind']) { "$($metadata['Kind'])" } else { 'Set' })
    HasMetadata   = ($null -ne $metadata)
    Complete      = $(if ($metadata) { [bool]$metadata['Complete'] } else { $null })
    PolicyCount   = $policyCount
    ReadErrors    = $readErrors
    MetadataError = $metadataError
    # Local time of the copy (metadata or folder name), or $null
    Time          = Get-BackupTime -Metadata $metadata -FolderName $Folder.Name
    FormatVersion = $(if ($metadata -and $null -ne $metadata['FormatVersion']) { $metadata['FormatVersion'] } else { $null })
    ComputerName  = $(if ($metadata -and $metadata['ComputerName']) { "$($metadata['ComputerName'])" } else { $null })
    OperatorName  = $(if ($operator -is [System.Collections.IDictionary] -and $operator['Name']) { "$($operator['Name'])" } else { $null })
  }
}

# Returns the backups of this computer, newest first: by the time of the copy (metadata, or the folder name for the
# previous format), then by folder name
function Get-BackupList {
  param(
    [Parameter(Mandatory = $true)]
    [string]$BackupsFolder
  )
  if (-not (Test-Path -LiteralPath $BackupsFolder -PathType Container)) { return @() }
  $summaries = @(Get-ChildItem -LiteralPath $BackupsFolder -Directory | ForEach-Object { Get-BackupSummary -Folder $_ })
  return @($summaries | Sort-Object -Property @(
      @{ Expression = { if ($null -ne $_.Time) { $_.Time } else { [DateTime]::MinValue } }; Descending = $true }
      @{ Expression = { $_.Name }; Descending = $true }
    ))
}

# Returns the newest backup created by applying a profile. Copies taken before a restore are skipped, so that
# "restore the last backup" undoes the last application and not the last restore. Incomplete backups are skipped too:
# the execution that created them stopped before changing anything (changes are only applied after the backup ends).
# Copies dated in the future (later than -Now plus a margin for daylight saving time) are skipped, so that a folder
# with a forged date is never taken for the last application
function Get-LatestApplyBackup {
  param(
    [Parameter(Mandatory = $true)]
    [string]$BackupsFolder,
    [Parameter()]
    [DateTime]$Now = (Get-Date)
  )
  $limit = $Now.Add($script:BackupFutureMargin)
  # A copy with unreadable files is still selected, so that the integrity check stops the restore instead of
  # silently falling back to an older copy
  return Get-BackupList -BackupsFolder $BackupsFolder | Where-Object {
    $_.Kind -ne 'PreRestore' -and $_.Complete -ne $false -and ($_.PolicyCount -gt 0 -or $_.ReadErrors -gt 0) -and
    ($null -eq $_.Time -or $_.Time -le $limit)
  } | Select-Object -First 1
}

# Checks a backup before restoring it. Returns the problems that should stop the restore (Errors) and the ones
# that only deserve a warning (Warnings). Backups without metadata (previous format) cannot be checked
function Test-BackupIntegrity {
  param(
    [Parameter(Mandatory = $true)]
    [string]$FolderPath
  )

  $errors = New-Object System.Collections.Generic.List[string]
  $warnings = New-Object System.Collections.Generic.List[string]

  foreach ($file in Get-BackupGroupFiles -FolderPath $FolderPath) {
    if (-not (Test-SafeName $file.BaseName)) {
      $errors.Add("El archivo '$($file.Name)' no tiene un nombre de grupo válido.")
    }
    try {
      $content = Read-BackupGroupFile -Path $file.FullName
    }
    catch {
      $errors.Add("El archivo '$($file.Name)' no se puede leer: $_")
      continue
    }
    foreach ($problem in (Get-BackupGroupProblems -Content $content)) {
      $errors.Add("[$($file.BaseName)] $problem")
    }
  }

  $metadata = $null
  try {
    $metadata = Read-BackupMetadata -FolderPath $FolderPath
  }
  catch {
    $errors.Add("$_")
  }

  if ($null -eq $metadata) {
    if ($errors.Count -eq 0) {
      $warnings.Add('La copia no tiene metadatos (formato anterior), por lo que no se puede comprobar su integridad.')
    }
  }
  else {
    $formatVersion = $metadata['FormatVersion']
    if ($formatVersion -is [ValueType] -and $formatVersion -isnot [bool] -and $formatVersion -gt $script:BackupFormatVersion) {
      $errors.Add("La copia tiene un formato ($formatVersion) más reciente que el que admite esta versión de la herramienta ($($script:BackupFormatVersion)).")
    }
    $machineId = Get-PropertyValue $script:Info 'MachineId'
    if (-not $metadata['MachineId']) {
      $errors.Add('Los metadatos de la copia no indican el equipo en el que se creó.')
    }
    elseif ($machineId -and $metadata['MachineId'] -ne $machineId) {
      $errors.Add("La copia pertenece a otro equipo ($($metadata['MachineId'])).")
    }
    # The same MachineGuid with another name usually means a cloned image: the copy may hold values of the original
    $computerName = Get-BackupComputerName
    if ($metadata['ComputerName'] -and $computerName -and "$($metadata['ComputerName'])" -ne $computerName) {
      $warnings.Add("La copia se creó en un equipo con otro nombre ('$($metadata['ComputerName'])'). Si este equipo procede de una imagen clonada, la copia puede contener valores de otro equipo.")
    }
    if ($metadata['ProfileName'] -and -not (Test-SafeName $metadata['ProfileName'])) {
      $errors.Add("El nombre del perfil de los metadatos no es válido.")
    }
    if (-not $metadata['Complete']) {
      $warnings.Add('La copia no llegó a completarse (la ejecución que la creó se interrumpió). Se restaurará lo que contiene.')
    }
    else {
      $listed = @()
      foreach ($group in @($metadata['Groups'])) {
        if ($group -isnot [System.Collections.IDictionary] -or -not (Test-SafeName $group['Name'])) {
          $errors.Add('Los metadatos contienen un grupo con un nombre no válido.')
          continue
        }
        $listed += $group['Name']
        $groupFile = Join-Path $FolderPath "$($group['Name']).json"
        if (-not (Test-Path -LiteralPath $groupFile -PathType Leaf)) {
          $errors.Add("Falta el archivo del grupo '$($group['Name'])'.")
        }
        elseif ((Get-FileHash -LiteralPath $groupFile -Algorithm SHA256).Hash -ne "$($group['Sha256'])") {
          $errors.Add("El archivo del grupo '$($group['Name'])' se ha modificado o está dañado.")
        }
      }
      foreach ($file in Get-BackupGroupFiles -FolderPath $FolderPath) {
        if ($file.BaseName -notin $listed) {
          $errors.Add("El archivo '$($file.Name)' no figura en los metadatos de la copia.")
        }
      }
    }
  }

  return [PSCustomObject]@{
    Errors   = @($errors)
    Warnings = @($warnings)
  }
}

# Builds the list of groups and policies to restore from the content of a backup, instead of the current profile
# manifest and configuration. The manifest only provides the order; groups and policies that are no longer in the
# profile are kept, so that they are reported as not restorable instead of being silently ignored. A group file that
# cannot be read does not stop the restore of the other groups: its policies are reported as manual actions
function Get-RestorePlan {
  param(
    [Parameter(Mandatory = $true)]
    [string]$FolderPath,
    [Parameter()]
    [AllowNull()]
    [object]$Manifest
  )

  $files = @(Get-BackupGroupFiles -FolderPath $FolderPath | Where-Object { Test-SafeName $_.BaseName })
  # Values are assigned before @(): @() around Get-PropertyValue would not unroll an array
  $manifestGroupList = Get-PropertyValue $Manifest 'Groups'
  $manifestGroups = @(if ($manifestGroupList) { $manifestGroupList })
  $manifestOrder = @($manifestGroups | ForEach-Object { Get-PropertyValue $_ 'Name' })

  $metadata = $null
  try { $metadata = Read-BackupMetadata -FolderPath $FolderPath } catch { Write-Verbose "Metadatos no válidos en ${FolderPath}: $_" }
  $metadataGroups = @(if ($metadata -and $metadata['Groups']) { @($metadata['Groups']) | Where-Object { $_ -is [System.Collections.IDictionary] } })
  $metadataOrder = @($metadataGroups | ForEach-Object { $_['Name'] })

  $fileNames = @($files | ForEach-Object { $_.BaseName })
  $groupNames = New-Object System.Collections.Generic.List[string]
  foreach ($name in @($metadataOrder + $manifestOrder + ($fileNames | Sort-Object))) {
    if ($name -in $fileNames -and -not $groupNames.Contains($name)) { $groupNames.Add($name) }
  }

  $plan = foreach ($groupName in $groupNames) {
    try {
      $content = Read-BackupGroupFile -Path (Join-Path $FolderPath "$groupName.json")
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      $readError = "$_"
      # The policies of the group are only known from the metadata
      $metadataGroup = $metadataGroups | Where-Object { $_['Name'] -eq $groupName } | Select-Object -First 1
      $lostPolicies = @(if ($metadataGroup) { @($metadataGroup['Policies']) | Where-Object { Test-SafeName $_ } })
      if ($lostPolicies.Count -eq 0) { $lostPolicies = @('(todas)') }
      Show-Warning "[$groupName] No se ha podido leer el archivo del grupo en la copia de seguridad, por lo que sus políticas no se restaurarán: $readError"
      foreach ($policyName in $lostPolicies) {
        Add-ManualAction -GroupName $groupName -PolicyName "$policyName" -Reason "No se ha podido leer el archivo del grupo en la copia de seguridad, por lo que la política no se puede restaurar: $readError"
      }
      continue
    }
    $backupPolicies = @(if ($content) { $content.PSObject.Properties | ForEach-Object { $_.Name } })
    $manifestGroup = $manifestGroups | Where-Object { (Get-PropertyValue $_ 'Name') -eq $groupName } | Select-Object -First 1
    $manifestPolicyList = Get-PropertyValue $manifestGroup 'Policies'
    $manifestPolicies = @(if ($manifestPolicyList) { $manifestPolicyList })
    $policies = @($manifestPolicies | Where-Object { $_ -in $backupPolicies }) + @($backupPolicies | Where-Object { $_ -notin $manifestPolicies } | Sort-Object)
    [PSCustomObject]@{
      Name     = $groupName
      Policies = @($policies)
    }
  }
  return @($plan)
}
