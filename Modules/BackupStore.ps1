###############################################################################
# BackupStore.ps1
# Metadatos, integridad y selección de las copias de seguridad.
#
# Cada copia es una carpeta Backups\<MachineId>\<marca de tiempo>_<perfil> con un
# archivo JSON por grupo (<grupo>.json) y un archivo de metadatos (_metadata.json).
# Las copias anteriores a este formato no tienen metadatos y siguen siendo válidas.
###############################################################################

$Script:BackupMetadataFileName = '_metadata.json'
$Script:BackupFormatVersion = 2

# Version of the tool, recorded in the metadata of each backup
. "$PSScriptRoot\Version.ps1"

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
  return [ordered]@{
    FormatVersion = $Script:BackupFormatVersion
    ToolVersion   = Get-WinEnsVersion
    Kind          = $Kind
    ProfileName   = $ProfileName
    Timestamp     = $Global:Info.Timestamp
    MachineId     = $Global:Info.MachineId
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
      Policies = @(if ($content) { $content.PSObject.Properties.Name })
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
  if ((Get-BackupGroupFiles -FolderPath $FolderPath).Count -eq 0) {
    Remove-Item -LiteralPath $FolderPath -Recurse -Force -ErrorAction SilentlyContinue
  }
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
  if ($metadata -and (Test-SafeName $metadata.ProfileName)) {
    $profileName = $metadata.ProfileName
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

  return [PSCustomObject]@{
    Name          = $Folder.Name
    FullName      = $Folder.FullName
    ProfileName   = $profileName
    Kind          = $(if ($metadata -and $metadata.Kind) { "$($metadata.Kind)" } else { 'Set' })
    HasMetadata   = ($null -ne $metadata)
    Complete      = $(if ($metadata) { [bool]$metadata.Complete } else { $null })
    PolicyCount   = $policyCount
    ReadErrors    = $readErrors
    MetadataError = $metadataError
  }
}

# Returns the backups of this computer, newest first
function Get-BackupList {
  param(
    [Parameter(Mandatory = $true)]
    [string]$BackupsFolder
  )
  if (-not (Test-Path -LiteralPath $BackupsFolder -PathType Container)) { return @() }
  return @(Get-ChildItem -LiteralPath $BackupsFolder -Directory | Sort-Object Name -Descending | ForEach-Object { Get-BackupSummary -Folder $_ })
}

# Returns the newest backup created by applying a profile. Copies taken before a restore are skipped, so that
# "restore the last backup" undoes the last application and not the last restore. Incomplete backups are skipped too:
# the execution that created them stopped before changing anything (changes are only applied after the backup ends)
function Get-LatestApplyBackup {
  param(
    [Parameter(Mandatory = $true)]
    [string]$BackupsFolder
  )
  # A copy with unreadable files is still selected, so that the integrity check stops the restore instead of
  # silently falling back to an older copy
  return Get-BackupList -BackupsFolder $BackupsFolder | Where-Object { $_.Kind -ne 'PreRestore' -and $_.Complete -ne $false -and ($_.PolicyCount -gt 0 -or $_.ReadErrors -gt 0) } | Select-Object -First 1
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
      $null = Read-BackupGroupFile -Path $file.FullName
    }
    catch {
      $errors.Add("El archivo '$($file.Name)' no se puede leer: $_")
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
    if ($metadata.MachineId -and $Global:Info.MachineId -and $metadata.MachineId -ne $Global:Info.MachineId) {
      $errors.Add("La copia pertenece a otro equipo ($($metadata.MachineId)).")
    }
    if ($metadata.ProfileName -and -not (Test-SafeName $metadata.ProfileName)) {
      $errors.Add("El nombre del perfil de los metadatos no es válido.")
    }
    if (-not $metadata.Complete) {
      $warnings.Add('La copia no llegó a completarse (la ejecución que la creó se interrumpió). Se restaurará lo que contiene.')
    }
    else {
      $listed = @()
      foreach ($group in @($metadata.Groups)) {
        if ($group -isnot [System.Collections.IDictionary] -or -not (Test-SafeName $group.Name)) {
          $errors.Add('Los metadatos contienen un grupo con un nombre no válido.')
          continue
        }
        $listed += $group.Name
        $groupFile = Join-Path $FolderPath "$($group.Name).json"
        if (-not (Test-Path -LiteralPath $groupFile -PathType Leaf)) {
          $errors.Add("Falta el archivo del grupo '$($group.Name)'.")
        }
        elseif ((Get-FileHash -LiteralPath $groupFile -Algorithm SHA256).Hash -ne "$($group.Sha256)") {
          $errors.Add("El archivo del grupo '$($group.Name)' se ha modificado o está dañado.")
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
# profile are kept, so that they are reported as not restorable instead of being silently ignored
function Get-RestorePlan {
  param(
    [Parameter(Mandatory = $true)]
    [string]$FolderPath,
    [Parameter()]
    [AllowNull()]
    [object]$Manifest
  )

  $files = @(Get-BackupGroupFiles -FolderPath $FolderPath | Where-Object { Test-SafeName $_.BaseName })
  $manifestGroups = @(if ($Manifest -and $Manifest.Groups) { $Manifest.Groups })
  $manifestOrder = @($manifestGroups | ForEach-Object { $_.Name })

  $metadata = $null
  try { $metadata = Read-BackupMetadata -FolderPath $FolderPath } catch { Write-Verbose "Metadatos no válidos en ${FolderPath}: $_" }
  $metadataOrder = @(if ($metadata -and $metadata.Groups) { @($metadata.Groups) | ForEach-Object { if ($_ -is [System.Collections.IDictionary]) { $_.Name } } })

  $fileNames = @($files | ForEach-Object { $_.BaseName })
  $groupNames = New-Object System.Collections.Generic.List[string]
  foreach ($name in @($metadataOrder + $manifestOrder + ($fileNames | Sort-Object))) {
    if ($name -in $fileNames -and -not $groupNames.Contains($name)) { $groupNames.Add($name) }
  }

  $plan = foreach ($groupName in $groupNames) {
    $content = Read-BackupGroupFile -Path (Join-Path $FolderPath "$groupName.json")
    $backupPolicies = @(if ($content) { $content.PSObject.Properties.Name })
    $manifestGroup = $manifestGroups | Where-Object { $_.Name -eq $groupName } | Select-Object -First 1
    $manifestPolicies = @(if ($manifestGroup -and $manifestGroup.Policies) { $manifestGroup.Policies })
    $policies = @($manifestPolicies | Where-Object { $_ -in $backupPolicies }) + @($backupPolicies | Where-Object { $_ -notin $manifestPolicies } | Sort-Object)
    [PSCustomObject]@{
      Name     = $groupName
      Policies = @($policies)
    }
  }
  return @($plan)
}
