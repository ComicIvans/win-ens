###############################################################################
# Utils.ps1
# Utility functions for the other files
###############################################################################

# Function to convert a PSCustomObject or IEnumerable to a hashtable recursively
function ConvertTo-HashtableRecursive {
  param(
    [Parameter(Mandatory)]
    [object]$Object,
    [Parameter()]
    [switch]$Ordered
  )

  if ($Object -is [PSCustomObject]) {
    $ht = if ($Ordered) { [ordered]@{} } else { @{} }
    foreach ($prop in $Object.PSObject.Properties) {
      $ht[$prop.Name] = if ($null -eq $prop.Value) { $null } else { ConvertTo-HashtableRecursive -Object $prop.Value -Ordered:$Ordered }
    }
    return $ht
  }
  elseif ($Object -is [System.Collections.IDictionary]) {
    $ht = if ($Ordered) { [ordered]@{} } else { @{} }
    $keys = if ($Ordered) { $Object.Keys | Sort-Object } else { $Object.Keys }
    foreach ($key in $keys) {
      $val = $Object[$key]
      $ht[$key] = if ($null -eq $val) { $null } else { ConvertTo-HashtableRecursive -Object $val -Ordered:$Ordered }
    }
    return $ht
  }
  elseif ($Object -is [System.Collections.IEnumerable] -and -not ($Object -is [string])) {
    $list = [System.Collections.Generic.List[object]]::new()
    foreach ($item in $Object) {
      $list.Add( $(if ($null -eq $item) { $null } else { ConvertTo-HashtableRecursive -Object $item -Ordered:$Ordered }) )
    }
    return , ($list.ToArray())
  }
  else {
    return $Object
  }
}

# Function to save the Info object of the execution to its JSON file
function Save-GlobalInfo {
  try {
    $jsonData = $script:Info | ConvertTo-Json -Depth 10
    # Remove previous content and write the new info
    $script:InfoFile.SetLength(0)
    $script:InfoWriter.WriteLine($jsonData)
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    $infoFileName = if ($script:InfoFile) { $script:InfoFile.Name } else { '' }
    Exit-WithError -Message "Error al guardar la información de ejecución en '$infoFileName'. $_" -Code -1
  }
}

# Function to save a group's backup to disk. The group is read from $script:GroupMetaStore[$GroupName]: its
# ActiveBackup (the dictionary being written: Backup, or PreRestoreBackup when restoring) is written to its open
# BackupStream/BackupWriter (opened by the Backup action of Invoke-Group). -PolicyName only labels the log
function Save-Backup {
  param(
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter()]
    [string]$PolicyName = ''
  )

  $label = if ($PolicyName) { "[$PolicyName]" } else { "[$GroupName]" }
  $groupMeta = $script:GroupMetaStore[$GroupName]
  $backupPath = Get-PropertyValue $groupMeta 'ActiveBackupPath'
  $fileName = if ($backupPath) { Split-Path -Path $backupPath -Leaf } else { "$GroupName.json" }
  $stream = Get-PropertyValue $groupMeta 'BackupStream'
  $writer = Get-PropertyValue $groupMeta 'BackupWriter'
  if ($null -eq $stream -or $null -eq $writer) {
    Exit-WithError "$label No se ha podido guardar el archivo de respaldo $fileName. El archivo no está abierto."
    return
  }

  # Convert the backup to a JSON string and save it to the file
  try {
    $jsonString = Get-PropertyValue $groupMeta 'ActiveBackup' | ConvertTo-Json -Depth 10
    # Remove previous content and write the new backup
    $stream.SetLength(0)
    $writer.WriteLine($jsonString)
    Show-Info -Message "$label Archivo de respaldo $fileName guardado." -NoConsole
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Exit-WithError "$label No se ha podido guardar el archivo de respaldo $fileName. $_"
  }
}

# Records a policy that the tool cannot (or must not) adjust and needs a manual action. These policies are not
# retried by the validation loop and are listed at the end of the execution
function Add-ManualAction {
  param(
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter(Mandatory = $true)]
    [string]$PolicyName,
    [Parameter(Mandatory = $true)]
    [string]$Reason
  )

  # Get-PropertyValue returns an array as one object: it is assigned first, then enumerated
  $manualActions = Get-PropertyValue $script:Info 'ManualActions'
  $current = @(@($manualActions) | Where-Object { $_ })
  $existing = @($current | Where-Object { $_.Group -eq $GroupName -and $_.Policy -eq $PolicyName })
  if ($existing.Count -gt 0) {
    $existing[0].Reason = $Reason
  }
  else {
    $updated = $current + @([PSCustomObject]@{ Group = $GroupName; Policy = $PolicyName; Reason = $Reason })
    if (Test-HasProperty $script:Info 'ManualActions') { $script:Info.ManualActions = $updated }
    elseif ($script:Info -is [System.Collections.IDictionary]) { $script:Info['ManualActions'] = $updated }
    elseif ($null -ne $script:Info) { $script:Info | Add-Member -NotePropertyName ManualActions -NotePropertyValue $updated -Force }
  }
  Save-GlobalInfo
}

# Returns the number of errors recorded in this execution
function Get-ExecutionErrorCount {
  if (-not $script:Info) { return 0 }
  $errors = Get-PropertyValue $script:Info 'Error'
  return @(@($errors) | Where-Object { $_ }).Count
}

# Function to test the structure of an object against a template. This does not validate objects inside arrays
Function Test-ObjectStructure {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$Template,
    [Parameter(Mandatory = $true)]
    [object]$Target,
    [Parameter()]
    [string[]]$SkipProperties = @(),
    [Parameter()]
    [switch]$AllowAdditionalProperties
  )

  $anyFail = $false

  # Normalize hashtable-like targets to PSCustomObject
  if ($Target -is [System.Collections.Hashtable] -or $Target -is [System.Collections.Specialized.OrderedDictionary]) {
    $converted = [PSCustomObject]@{}
    foreach ($key in $Target.Keys) {
      $converted | Add-Member -MemberType NoteProperty -Name $key -Value $Target[$key]
    }
    $Target = $converted
  }

  $templateProps = @($Template | Get-Member -MemberType NoteProperty | ForEach-Object { $_.Name })
  $targetProps = @($Target | Get-Member -MemberType NoteProperty | ForEach-Object { $_.Name })

  # Check for properties in the template that are not found in the target
  $missing = @($templateProps | Where-Object { $_ -notin $targetProps })
  if ($missing.Count -gt 0) {
    Show-Warning "Las siguientes propiedades no se encontraron: $($missing -join ', ')" -NoConsole
    return $false
  }

  # Check for properties in the target that are not found in the template
  if (-not $AllowAdditionalProperties) {
    $unknown = @($targetProps | Where-Object { $_ -notin $templateProps })
    if ($unknown.Count -gt 0) {
      Show-Warning "Se encontraron las siguientes propiedades desconocidas: $($unknown -join ', ')" -NoConsole
      return $false
    }
  }

  # For all non-null properties shared between the objects, check if their values have the same type
  $sharedProps = @($templateProps | Where-Object { ($_ -in $targetProps) -and ($_ -notin $SkipProperties) -and ($null -ne $Template.$_) })
  foreach ($sharedProp in $sharedProps) {
    $targetValue = $Target.$sharedProp
    if ($null -eq $targetValue) {
      Show-Warning "La propiedad '$sharedProp' tiene un valor nulo en lugar de un valor de tipo '$($Template.$sharedProp.GetType())'." -NoConsole
      $anyFail = $true
    }
    elseif ($Template.$sharedProp.GetType() -ne $targetValue.GetType()) {
      Show-Warning "La propiedad '$sharedProp' tiene un tipo '$($targetValue.GetType())' en lugar de '$($Template.$sharedProp.GetType())'." -NoConsole
      $anyFail = $true
    }
  }

  if ($anyFail) {
    return $false
  }

  $sharedProps = @($sharedProps | Where-Object { $_ -notin $SkipProperties })
  # For any properties that are PSObjects, do a recursive call to compare their properties
  foreach ($sharedProp in $sharedProps) {
    if ($Template.$sharedProp -is [PSCustomObject]) {
      Show-Info "Comparando la propiedad '$sharedProp'..." -NoConsole
      if (-not (Test-ObjectStructure -Template $Template.$sharedProp -Target $Target.$sharedProp -SkipProperties $SkipProperties -AllowAdditionalProperties:$AllowAdditionalProperties)) {
        $anyFail = $true
      }
    }
  }

  return -not $anyFail
}