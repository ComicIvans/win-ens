###############################################################################
# Catalog.ps1
# Shared policy catalog. Each policy is defined once, in
# Policies\<group>\<policy>.psd1 (a data file with its metadata) or, for Custom
# policies, Policies\<group>\<policy>.ps1 (metadata and functions), and each
# profile lists the policies it uses in its manifest
# (Profiles\<profile>\profile.manifest.json).
# A profile can replace a policy of the catalog (for example, with another
# expected value) with its own file in Profiles\<profile>\<group>\<policy>.psd1
# (or .ps1), and it can add policies of its own in the same way.
# The exceptions that the organisation declares in the configuration
# (PolicyExceptions) are applied to the metadata of each policy here
# (Resolve-PolicyException), and the manifests are written by the tools only
# (Sync-ProfileManifestFile, tools\Update-Manifests.ps1).
# This file does not depend on the rest of the module: the tools dot-source it
# on its own.
###############################################################################

# Same rule as Test-SafeName: names are used in paths and in backups
$script:CatalogNamePattern = '\A[A-Za-z0-9_-]{1,128}\z'

# Extensions of the files that define a policy, in order of preference within a folder
$script:PolicyFileExtensions = @('.psd1', '.ps1')

# Keys that go first, in this order, in the metadata object of a policy read from a .psd1 file: the identification of
# the policy, then the fields that say what object a policy of the types added in 3.0.0 acts on (the kind and pattern
# of a Windows component, the GUID of an audit subcategory, the mode of a file ACL) and whether a registry policy needs
# its key to exist. The other keys follow in ordinal order
$script:PolicyCanonicalKeys = @('Name', 'Description', 'Type', 'EnsMeasure', 'Kind', 'Pattern', 'SubcategoryGuid', 'Mode', 'RequireExistingKey')

function Test-CatalogName {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Name
  )
  return ($Name -is [string] -and $Name -cmatch $script:CatalogNamePattern)
}

# Value of an optional member of an object (PSCustomObject or dictionary), or $null. Catalog.ps1 can be loaded on its
# own, so it does not use Get-PropertyValue (Strict.ps1)
function Get-CatalogMemberValue {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$InputObject,
    [Parameter(Mandatory = $true)]
    [string]$Name
  )
  if ($null -eq $InputObject) { return $null }
  if ($InputObject -is [System.Collections.IDictionary]) {
    if ($InputObject.Contains($Name)) { $value = $InputObject[$Name] } else { return $null }
  }
  else {
    $property = $InputObject.PSObject.Properties[$Name]
    if ($null -eq $property) { return $null }
    $value = $property.Value
  }
  # Arrays are returned as they are (an array of one element is not unrolled into its element)
  if ($value -is [System.Array]) { return , $value }
  return $value
}

# Root folder of the tool (the one that contains Policies and Profiles): three levels above Modules\WinEns\Private
function Get-CatalogRootPath {
  return (Split-Path -Path (Split-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -Parent) -Parent)
}

# Folder of the shared catalog, next to the Profiles folder
function Get-PolicyCatalogPath {
  return (Join-Path (Get-CatalogRootPath) 'Policies')
}

# Folder of the profiles
function Get-ProfilesRootPath {
  return (Join-Path (Get-CatalogRootPath) 'Profiles')
}

# File that defines a policy inside one folder (.psd1 or .ps1), or $null. Both files for the same policy in the same
# folder is an error: it would not be clear which one is used
function Find-PolicyFile {
  param(
    [Parameter(Mandatory = $true)]
    [string]$FolderPath,
    [Parameter(Mandatory = $true)]
    [string]$PolicyName
  )
  $found = @(foreach ($extension in $script:PolicyFileExtensions) {
      $candidate = Join-Path $FolderPath "$PolicyName$extension"
      if (Test-Path -LiteralPath $candidate -PathType Leaf) { $candidate }
    })
  if ($found.Count -gt 1) {
    throw "La política '$PolicyName' tiene una definición duplicada en '$FolderPath' ($($found -join ', ')): debe existir solo un archivo .psd1 o .ps1."
  }
  if ($found.Count -eq 1) { return $found[0] }
  return $null
}

# File that defines a policy for a profile: the profile's own file if it has one, otherwise the one of the catalog.
# Within each folder, the .psd1 file or the .ps1 file (both is an error). Returns @{ Path; Source }, or $null when
# neither exists or a name is not valid
function Resolve-PolicyScript {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter(Mandatory = $true)]
    [string]$PolicyName,
    [Parameter()]
    [string]$ProfilePath = (Join-Path (Get-ProfilesRootPath) $ProfileName),
    [Parameter()]
    [string]$CatalogPath = (Get-PolicyCatalogPath)
  )

  if (-not (Test-CatalogName $GroupName) -or -not (Test-CatalogName $PolicyName)) { return $null }
  $own = Find-PolicyFile -FolderPath (Join-Path $ProfilePath $GroupName) -PolicyName $PolicyName
  if ($own) {
    return [PSCustomObject]@{ Path = $own; Source = 'Profile' }
  }
  $shared = Find-PolicyFile -FolderPath (Join-Path $CatalogPath $GroupName) -PolicyName $PolicyName
  if ($shared) {
    return [PSCustomObject]@{ Path = $shared; Source = 'Catalog' }
  }
  return $null
}

# Whether a group exists for a profile: in the catalog or among the profile's own policies
function Test-PolicyGroup {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter()]
    [string]$ProfilePath = (Join-Path (Get-ProfilesRootPath) $ProfileName),
    [Parameter()]
    [string]$CatalogPath = (Get-PolicyCatalogPath)
  )

  if (-not (Test-CatalogName $GroupName)) { return $false }
  return ((Test-Path -LiteralPath (Join-Path $ProfilePath $GroupName) -PathType Container) -or
    (Test-Path -LiteralPath (Join-Path $CatalogPath $GroupName) -PathType Container))
}

# Files that define policies in a group folder (.psd1 and .ps1), sorted by name. The same policy defined by both
# files is an error
function Get-PolicyFiles {
  param(
    [Parameter(Mandatory = $true)]
    [string]$FolderPath
  )
  # -Filter '*.ps1' would also match '*.ps1xml', so the extension is compared
  $files = @(Get-ChildItem -LiteralPath $FolderPath -File | Where-Object { $script:PolicyFileExtensions -contains $_.Extension } | Sort-Object Name)
  $seen = @{}
  foreach ($file in $files) {
    # The keys of a hashtable ignore case, like the file system
    if ($seen.ContainsKey($file.BaseName)) {
      throw "La política '$($file.BaseName)' tiene una definición duplicada en '$FolderPath' ($($seen[$file.BaseName]), $($file.Name)): debe existir solo un archivo .psd1 o .ps1."
    }
    $seen[$file.BaseName] = $file.Name
  }
  return , $files
}

# Policies of a profile, without changing anything:
# - the groups and policies of the manifest, in its order;
# - followed by the profile's own policies that the manifest does not list (alphabetically), so that a policy added
#   to a profile folder is not ignored.
# Throws if the manifest cannot be read or a policy has a duplicate definition.
# Returns:
#   [PSCustomObject] @{
#     Manifest = <manifest read from disk, or $null>
#     Listed   = @( @{ Name; Policies } )  # manifest order plus the profile's own policies, including missing ones
#     Groups   = @( @{ Name; Policies } )  # only the policies whose file exists (what is executed)
#     Missing  = @( 'Group/Policy' )       # listed in the manifest, but neither in the profile nor in the catalog
#     Scripts  = @( @{ Group; Policy; Path; Source } )  # file (.psd1 or .ps1) of each executed policy
#   }
function Get-ProfilePolicyList {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfilePath,
    [Parameter()]
    [string]$CatalogPath = (Get-PolicyCatalogPath)
  )

  $profileName = Split-Path -Path $ProfilePath -Leaf
  $manifestPath = Join-Path $ProfilePath 'profile.manifest.json'
  $manifest = $null
  if (Test-Path -LiteralPath $manifestPath -PathType Leaf) {
    $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
  }

  # Groups and policies in the order of the manifest
  $order = New-Object System.Collections.Generic.List[string]
  $listed = @{}
  # Get-CatalogMemberValue returns an array as one object: it is assigned before @(), which would wrap it again
  $manifestGroups = Get-CatalogMemberValue $manifest 'Groups'
  foreach ($group in @($manifestGroups)) {
    if ($null -eq $group) { continue }
    $groupName = "$(Get-CatalogMemberValue $group 'Name')"
    if (-not $groupName) { continue }
    if (-not $listed.ContainsKey($groupName)) {
      $order.Add($groupName)
      $listed[$groupName] = New-Object System.Collections.Generic.List[string]
    }
    $groupPolicies = Get-CatalogMemberValue $group 'Policies'
    foreach ($policy in @($groupPolicies)) {
      # -notcontains ignores case, like the file system and the dictionaries that store the policies
      if ($policy -and $listed[$groupName] -notcontains "$policy") { $listed[$groupName].Add("$policy") }
    }
  }

  # The profile's own policies that the manifest does not list
  if (Test-Path -LiteralPath $ProfilePath -PathType Container) {
    foreach ($dir in @(Get-ChildItem -LiteralPath $ProfilePath -Directory | Sort-Object Name)) {
      $files = Get-PolicyFiles -FolderPath $dir.FullName
      if ($files.Count -eq 0) { continue }
      if (-not $listed.ContainsKey($dir.Name)) {
        $order.Add($dir.Name)
        $listed[$dir.Name] = New-Object System.Collections.Generic.List[string]
      }
      foreach ($file in $files) {
        if ($listed[$dir.Name] -notcontains $file.BaseName) { $listed[$dir.Name].Add($file.BaseName) }
      }
    }
  }

  $listedGroups = New-Object System.Collections.Generic.List[object]
  $groups = New-Object System.Collections.Generic.List[object]
  $missing = New-Object System.Collections.Generic.List[string]
  $scripts = New-Object System.Collections.Generic.List[object]
  foreach ($groupName in $order) {
    $existing = New-Object System.Collections.Generic.List[string]
    foreach ($policyName in $listed[$groupName]) {
      $resolved = Resolve-PolicyScript -ProfileName $profileName -GroupName $groupName -PolicyName $policyName -ProfilePath $ProfilePath -CatalogPath $CatalogPath
      if ($resolved) {
        $existing.Add($policyName)
        $scripts.Add([PSCustomObject]@{ Group = $groupName; Policy = $policyName; Path = $resolved.Path; Source = $resolved.Source })
      }
      else {
        $missing.Add("$groupName/$policyName")
      }
    }
    $listedGroups.Add([PSCustomObject]@{ Name = $groupName; Policies = $listed[$groupName].ToArray() })
    if ($existing.Count -gt 0) {
      $groups.Add([PSCustomObject]@{ Name = $groupName; Policies = $existing.ToArray() })
    }
  }

  return [PSCustomObject]@{
    Manifest = $manifest
    Listed   = $listedGroups.ToArray()
    Groups   = $groups.ToArray()
    Missing  = $missing.ToArray()
    Scripts  = $scripts.ToArray()
  }
}

# Reads the metadata of a policy from its file and returns it as a PSCustomObject:
# - .psd1: a data file with a hashtable. Its keys become the properties of the object, in a fixed order: Name,
#   Description, Type, EnsMeasure, then the others sorted ordinally. A .psd1 cannot define a Custom policy, which
#   needs functions.
# - .ps1: the script is run in a child scope and its $PolicyMeta object is returned ($null if it does not define it).
#   The functions of a Custom policy are not kept: they are loaded when the policy is executed.
# A policy with ConfigValueKey takes its expected value from that key of -Config when it holds a non-empty value:
# that exact value is required (ComparisonMethod 'AllowedValues') and the SetNotice is dropped
function Import-PolicyDefinition {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path,
    [Parameter()]
    [AllowNull()]
    [object]$Config = $null
  )

  $extension = [System.IO.Path]::GetExtension($Path)
  if ($extension -eq '.psd1') {
    $data = Import-PowerShellDataFile -LiteralPath $Path
    if ($data -isnot [System.Collections.IDictionary]) {
      throw "El archivo de la política '$Path' no contiene una tabla de datos válida."
    }
    if ("$($data['Type'])" -eq 'Custom') {
      throw "La política '$Path' es de tipo 'Custom' y debe definirse en un archivo .ps1, no en un .psd1."
    }

    Set-PolicyConfigValue -Definition $data -Config $Config

    # Canonical keys first, then the others in ordinal order (the same on every culture and version of PowerShell)
    $ordered = [ordered]@{}
    foreach ($key in $script:PolicyCanonicalKeys) {
      if ($data.Contains($key)) { $ordered[$key] = $data[$key] }
    }
    $rest = [string[]]@($data.Keys | Where-Object { $script:PolicyCanonicalKeys -notcontains $_ })
    [Array]::Sort($rest, [StringComparer]::Ordinal)
    foreach ($key in $rest) { $ordered[$key] = $data[$key] }
    return [PSCustomObject]$ordered
  }
  elseif ($extension -eq '.ps1') {
    # $PolicyMeta is cleared first, so that a variable with that name in a calling scope is never returned
    $definition = & {
      $PolicyMeta = $null
      $null = . $Path
      $PolicyMeta
    }
    if ($null -eq $definition) { return $null }
    Set-PolicyConfigValue -Definition $definition -Config $Config
    return $definition
  }
  throw "El archivo de la política '$Path' no tiene una extensión válida (.psd1 o .ps1)."
}

# Applies ConfigValueKey to the metadata of a policy (hashtable or PSCustomObject): when -Config has a non-empty
# value V for that key, ExpectedValue = V, ComparisonMethod = 'AllowedValues', AllowedValues = @(V), SetNotice = $null
function Set-PolicyConfigValue {
  param(
    [Parameter(Mandatory = $true)]
    [object]$Definition,
    [Parameter()]
    [AllowNull()]
    [object]$Config = $null
  )

  $configKey = "$(Get-CatalogMemberValue $Definition 'ConfigValueKey')".Trim()
  if (-not $configKey -or $null -eq $Config) { return }
  $value = "$(Get-CatalogMemberValue $Config $configKey)".Trim()
  if (-not $value) { return }

  $changes = [ordered]@{
    ExpectedValue    = $value
    ComparisonMethod = 'AllowedValues'
    AllowedValues    = @($value)
    SetNotice        = $null
  }
  foreach ($name in $changes.Keys) {
    if ($Definition -is [System.Collections.IDictionary]) {
      $Definition[$name] = $changes[$name]
    }
    else {
      $Definition | Add-Member -NotePropertyName $name -NotePropertyValue $changes[$name] -Force
    }
  }
}

# Whether an object (PSCustomObject or dictionary) has a member, whatever its value
function Test-CatalogMember {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$InputObject,
    [Parameter(Mandatory = $true)]
    [string]$Name
  )
  if ($null -eq $InputObject) { return $false }
  if ($InputObject -is [System.Collections.IDictionary]) { return $InputObject.Contains($Name) }
  return ($null -ne $InputObject.PSObject.Properties[$Name])
}

# Sets a member of an object (PSCustomObject or dictionary), adding it when it does not exist
function Set-CatalogMemberValue {
  param(
    [Parameter(Mandatory = $true)]
    [object]$InputObject,
    [Parameter(Mandatory = $true)]
    [string]$Name,
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )
  if ($InputObject -is [System.Collections.IDictionary]) {
    $InputObject[$Name] = $Value
  }
  else {
    $InputObject | Add-Member -NotePropertyName $Name -NotePropertyValue $Value -Force
  }
}

###############################################################################
# Exceptions of the organisation (config.json, key PolicyExceptions)
###############################################################################

# Justification of the automatic exception of the policies that would break the integration of a virtual machine with
# its hypervisor (AccessRisk 'VirtualMachine'), applied when the configuration key VirtualMachineExceptions is not false
$script:VirtualMachineExceptionJustification = 'Máquina virtual: el servicio es necesario para la integración con el hipervisor'

# Whether a value is an integer (an integer type, or text with only digits)
function Test-CatalogInteger {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )
  if ($null -eq $Value -or $Value -is [bool]) { return $false }
  if ($Value -is [System.Collections.IEnumerable] -and $Value -isnot [string]) { return $false }
  return ("$Value".Trim() -match '\A-?\d+\z')
}

# Checks that the alternative value of an exception can be checked and applied by the policy: otherwise Set would
# write a value that the policy never accepts, and the validation would retry it until the iteration limit. Throws
# with the reason when it cannot
function Assert-PolicyExceptionValue {
  param(
    [Parameter(Mandatory = $true)]
    [object]$PolicyMeta,
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )

  $policyName = "$(Get-CatalogMemberValue $PolicyMeta 'Name')"
  $type = "$(Get-CatalogMemberValue $PolicyMeta 'Type')"
  $method = "$(Get-CatalogMemberValue $PolicyMeta 'ComparisonMethod')"
  $isList = $Value -is [System.Collections.IEnumerable] -and $Value -isnot [string]
  $prefix = "El valor alternativo de la excepción de la política '$policyName'"

  if ($type -eq 'Custom') {
    throw "La política '$policyName' es de tipo Custom y no admite un valor alternativo ('Value') en PolicyExceptions. Quita 'Value' para declararla como excepción justificada."
  }

  # Methods of the types added in 3.0.0
  switch ($method) {
    'Absent' {
      throw "La política '$policyName' elimina componentes de Windows y no admite un valor alternativo ('Value') en PolicyExceptions. Para conservarlos, declara una excepción justificada sin 'Value'."
    }
    'KeepOnly' {
      # The list replaces the optional features that are kept
      $texts = @(@($Value) | Where-Object { $_ -is [string] -and $_.Trim() -ne '' })
      if ($null -eq $Value -or $Value -is [System.Collections.IDictionary] -or $texts.Count -eq 0 -or $texts.Count -ne @($Value).Count) {
        throw "$prefix debe ser la lista (textos no vacíos) de las características opcionales que se mantienen."
      }
      return
    }
    'AuditSetting' {
      $settings = @('NoAuditing', 'Success', 'Failure', 'SuccessAndFailure')
      if ($Value -isnot [string] -or $settings -cnotcontains $Value) {
        throw "$prefix debe ser uno de estos valores: $($settings -join ', ')."
      }
      return
    }
    'SecurityDescriptor' {
      $isSddl = $Value -is [string] -and $Value.StartsWith('D:', [System.StringComparison]::Ordinal)
      if ($isSddl) {
        try { $null = New-Object System.Security.AccessControl.RawSecurityDescriptor -ArgumentList $Value }
        catch { $isSddl = $false }
      }
      if (-not $isSddl) { throw "$prefix debe ser una DACL en formato SDDL que empiece por 'D:'." }
      return
    }
  }

  switch ($method) {
    { $_ -in @('GreaterOrEqual', 'LessOrEqual') } {
      if (-not (Test-CatalogInteger $Value)) { throw "$prefix debe ser un número entero." }
      $number = [long]"$Value"
      $minimum = Get-CatalogMemberValue $PolicyMeta 'MinimumValue'
      $maximum = Get-CatalogMemberValue $PolicyMeta 'MaximumValue'
      if ((Test-CatalogInteger $minimum) -and $number -lt [long]"$minimum") { throw "$prefix ($number) es menor que el mínimo que admite la política ($minimum)." }
      if ((Test-CatalogInteger $maximum) -and $number -gt [long]"$maximum") { throw "$prefix ($number) es mayor que el máximo que admite la política ($maximum)." }
    }
    { $_ -in @('PrivilegeSet', 'ExactSet', 'Subset') } {
      if ($null -eq $Value) { throw "$prefix no puede ser nulo." }
      if (@(@($Value) | Where-Object { $_ -isnot [string] }).Count -gt 0) { throw "$prefix debe ser un texto o una lista de textos." }
    }
    default {
      # AllowedValues, NotEmpty and the start type of a service: one value
      if ($isList) { throw "$prefix debe ser un único valor, no una lista." }
    }
  }

  if ($type -eq 'Registry') {
    $valueKind = "$(Get-CatalogMemberValue $PolicyMeta 'ValueKind')"
    $valid = switch ($valueKind) {
      { $_ -in @('DWord', 'QWord') } { Test-CatalogInteger $Value }
      { $_ -in @('String', 'ExpandString') } { $Value -is [string] -or (Test-CatalogInteger $Value) }
      'MultiString' { @(@($Value) | Where-Object { $_ -isnot [string] }).Count -eq 0 }
      default { $true }
    }
    if (-not $valid) { throw "$prefix no es válido para un valor de registro de tipo '$valueKind'." }
  }
  elseif ($type -eq 'Service' -and (Get-Command -Name ConvertTo-ServiceStartValue -ErrorAction SilentlyContinue)) {
    if ($null -eq (ConvertTo-ServiceStartValue $Value)) { throw "$prefix ('$Value') no es un tipo de inicio de servicio válido." }
  }
}

# Applies to the metadata of a policy the exception that the organisation declares for it in the configuration
# (PolicyExceptions.<Profile>.<Policy> = { Justification; ApprovedBy; Date; Value (optional) }), or the automatic
# exception of the policies that would break the integration of this virtual machine with its hypervisor. It always
# adds the runtime property Exception to -PolicyMeta:
#   $null, or [PSCustomObject]@{ Justification; ApprovedBy; Date; HasValue; Value }
# HasValue is true when the entry has a key 'Value' with a value other than null. Then the expected value of the policy
# is replaced by Value (and AllowedValues becomes @(Value), for the policies that compare with a list of allowed
# values), so that the policy is checked and applied with it. Without Value the policy is a justified exception: it is
# neither checked against the profile nor applied (ProfileExecutor).
# -Config defaults to the configuration of the module; -VirtualizationPlatform is the result of
# Get-VirtualizationPlatform ($null on a physical computer, or when it has not been checked). Throws when the entry has
# no justification or its value cannot be used by the policy
function Resolve-PolicyException {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter(Mandatory = $true)]
    [object]$PolicyMeta,
    [Parameter()]
    [AllowNull()]
    [object]$Config,
    [Parameter()]
    [AllowNull()]
    [object]$VirtualizationPlatform = $null
  )

  # This file can be loaded on its own (tools), where the configuration of the module does not exist
  if (-not $PSBoundParameters.ContainsKey('Config')) {
    $Config = Get-Variable -Name Config -Scope Script -ValueOnly -ErrorAction SilentlyContinue
  }

  $policyName = "$(Get-CatalogMemberValue $PolicyMeta 'Name')"
  $exception = $null

  $profileExceptions = Get-CatalogMemberValue (Get-CatalogMemberValue $Config 'PolicyExceptions') $ProfileName
  $entry = if ($policyName) { Get-CatalogMemberValue $profileExceptions $policyName } else { $null }
  if ($null -ne $entry) {
    $justification = "$(Get-CatalogMemberValue $entry 'Justification')".Trim()
    if (-not $justification) {
      throw "La excepción de la política '$policyName' del perfil '$ProfileName' (PolicyExceptions) no tiene justificación."
    }
    $date = Get-CatalogMemberValue $entry 'Date'
    # PowerShell 7 may read a date of the JSON as a DateTime
    $dateText = if ($date -is [datetime]) { $date.ToString('yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture) } elseif ($null -ne $date) { "$date" } else { '' }
    $value = Get-CatalogMemberValue $entry 'Value'
    $hasValue = (Test-CatalogMember $entry 'Value') -and $null -ne $value

    if ($hasValue) {
      Assert-PolicyExceptionValue -PolicyMeta $PolicyMeta -Value $value
      # The set methods (and the list of optional features that are kept) keep the expected set as a list, also when the
      # exception gives a single identity or text
      $expected = if ("$(Get-CatalogMemberValue $PolicyMeta 'ComparisonMethod')" -in @('PrivilegeSet', 'ExactSet', 'Subset', 'KeepOnly')) { , @($value) } else { $value }
      Set-CatalogMemberValue -InputObject $PolicyMeta -Name 'ExpectedValue' -Value $expected
      if ("$(Get-CatalogMemberValue $PolicyMeta 'ComparisonMethod')" -eq 'AllowedValues' -or (Test-CatalogMember $PolicyMeta 'AllowedValues')) {
        Set-CatalogMemberValue -InputObject $PolicyMeta -Name 'AllowedValues' -Value @($value)
      }
    }

    $exception = [PSCustomObject]@{
      Justification = $justification
      ApprovedBy    = "$(Get-CatalogMemberValue $entry 'ApprovedBy')"
      Date          = $dateText
      HasValue      = [bool]$hasValue
      Value         = $(if ($hasValue) { $value } else { $null })
    }
  }
  elseif ($VirtualizationPlatform -and "$(Get-CatalogMemberValue $PolicyMeta 'AccessRisk')" -eq 'VirtualMachine' -and
    (Get-CatalogMemberValue $Config 'VirtualMachineExceptions') -ne $false) {
    $exception = [PSCustomObject]@{
      Justification = $script:VirtualMachineExceptionJustification
      ApprovedBy    = 'Configuración (VirtualMachineExceptions)'
      Date          = ''
      HasValue      = $false
      Value         = $null
    }
  }

  Set-CatalogMemberValue -InputObject $PolicyMeta -Name 'Exception' -Value $exception
}

###############################################################################
# Profile manifests (written by tools\Update-Manifests.ps1, never at runtime)
###############################################################################

# Escapes a string for JSON. Non-ASCII characters are kept as they are (the manifests are UTF-8)
function ConvertTo-CatalogJsonString {
  param(
    [Parameter()]
    [AllowEmptyString()]
    [string]$Text
  )
  $builder = New-Object System.Text.StringBuilder
  [void]$builder.Append('"')
  foreach ($char in $Text.ToCharArray()) {
    switch ($char) {
      '"' { [void]$builder.Append('\"'); continue }
      '\' { [void]$builder.Append('\\'); continue }
      "`n" { [void]$builder.Append('\n'); continue }
      "`r" { [void]$builder.Append('\r'); continue }
      "`t" { [void]$builder.Append('\t'); continue }
      default {
        if ([int]$char -lt 0x20) { [void]$builder.Append(('\u{0:x4}' -f [int]$char)) }
        else { [void]$builder.Append($char) }
      }
    }
  }
  [void]$builder.Append('"')
  return $builder.ToString()
}

# Writes a value as JSON with an indentation of two spaces, the same on every version of PowerShell (ConvertTo-Json
# of Windows PowerShell 5.1 aligns the values in wide columns). Supports dictionaries, objects, lists, strings, numbers,
# booleans and $null
function ConvertTo-CatalogJson {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value,
    [Parameter()]
    [int]$Depth = 0
  )
  $indent = '  ' * ($Depth + 1)
  $closing = '  ' * $Depth
  if ($null -eq $Value) { return 'null' }
  if ($Value -is [string]) { return (ConvertTo-CatalogJsonString -Text $Value) }
  if ($Value -is [bool]) { return $(if ($Value) { 'true' } else { 'false' }) }
  if ($Value -is [int] -or $Value -is [long] -or $Value -is [double] -or $Value -is [decimal]) {
    return ([System.Convert]::ToString($Value, [System.Globalization.CultureInfo]::InvariantCulture))
  }
  if ($Value -is [System.Collections.IDictionary] -or $Value -is [System.Management.Automation.PSCustomObject]) {
    # @() around the 'if': assigning its output directly would unroll a single pair into its name and value
    $pairs = @(if ($Value -is [System.Collections.IDictionary]) {
        @(foreach ($key in $Value.Keys) { , @("$key", $Value[$key]) })
      }
      else {
        @(foreach ($property in $Value.PSObject.Properties) { , @($property.Name, $property.Value) })
      })
    if ($pairs.Count -eq 0) { return '{}' }
    $members = @(foreach ($pair in $pairs) { "$indent$(ConvertTo-CatalogJsonString -Text $pair[0]): $(ConvertTo-CatalogJson -Value $pair[1] -Depth ($Depth + 1))" })
    return "{`r`n$($members -join ",`r`n")`r`n$closing}"
  }
  if ($Value -is [System.Collections.IEnumerable]) {
    $items = @(foreach ($item in $Value) { "$indent$(ConvertTo-CatalogJson -Value $item -Depth ($Depth + 1))" })
    if ($items.Count -eq 0) { return '[]' }
    return "[`r`n$($items -join ",`r`n")`r`n$closing]"
  }
  return (ConvertTo-CatalogJsonString -Text "$Value")
}

# Text of a profile manifest: Name, Baseline (when it has one), Legacy (only when it is true: a profile of a previous
# guide, kept for the organisations that still use it), Notice (when it is not empty: a text shown when the profile is
# selected) and Groups (@{ Name; Policies }), as JSON with an indentation of two spaces, CRLF line endings and a final
# line break
function ConvertTo-ProfileManifestJson {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Name,
    [Parameter()]
    [AllowNull()]
    [object]$Baseline = $null,
    [Parameter()]
    [object[]]$Groups = @(),
    [Parameter()]
    [bool]$Legacy = $false,
    [Parameter()]
    [AllowNull()]
    [AllowEmptyString()]
    [string]$Notice = ''
  )
  $manifest = [ordered]@{ Name = $Name }
  if ($null -ne $Baseline) { $manifest.Baseline = $Baseline }
  if ($Legacy) { $manifest.Legacy = $true }
  if ($Notice) { $manifest.Notice = $Notice }
  $manifest.Groups = @(foreach ($group in $Groups) {
      if ($null -eq $group) { continue }
      $groupPolicies = Get-CatalogMemberValue $group 'Policies'
      [ordered]@{ Name = "$(Get-CatalogMemberValue $group 'Name')"; Policies = @(@($groupPolicies) | Where-Object { $null -ne $_ } | ForEach-Object { "$_" }) }
    })
  return "$(ConvertTo-CatalogJson -Value $manifest)`r`n"
}

# Policies that a profile executes but its manifest does not list (its own files added to the profile folder), as
# 'Group/Policy'. -List is the result of Get-ProfilePolicyList
function Get-ProfileUnlistedPolicy {
  param(
    [Parameter(Mandatory = $true)]
    [object]$List
  )
  $inManifest = @{}
  $manifestGroups = Get-CatalogMemberValue (Get-CatalogMemberValue $List 'Manifest') 'Groups'
  foreach ($group in @($manifestGroups)) {
    if ($null -eq $group) { continue }
    $groupPolicies = Get-CatalogMemberValue $group 'Policies'
    foreach ($policy in @($groupPolicies)) {
      # The keys of a hashtable ignore case, like the file system
      if ($policy) { $inManifest["$(Get-CatalogMemberValue $group 'Name')/$policy"] = $true }
    }
  }
  $listedGroups = Get-CatalogMemberValue $List 'Listed'
  return , @(foreach ($group in @($listedGroups)) {
      if ($null -eq $group) { continue }
      $groupPolicies = Get-CatalogMemberValue $group 'Policies'
      foreach ($policy in @($groupPolicies)) {
        $key = "$(Get-CatalogMemberValue $group 'Name')/$policy"
        if (-not $inManifest.ContainsKey($key)) { $key }
      }
    })
}

# Header fields of a manifest read from disk that the manifest writer keeps: @{ Name; Baseline; Legacy (bool);
# Notice (text, empty when it has none) }. -Manifest is the object of ConvertFrom-Json, or $null; -DefaultName is used
# when the manifest has no name
function Get-ProfileManifestHeaderFields {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Manifest,
    [Parameter()]
    [string]$DefaultName = ''
  )
  $manifestName = "$(Get-CatalogMemberValue $Manifest 'Name')"
  $notice = Get-CatalogMemberValue $Manifest 'Notice'
  return [PSCustomObject]@{
    Name     = $(if ($manifestName) { $manifestName } else { $DefaultName })
    Baseline = Get-CatalogMemberValue $Manifest 'Baseline'
    Legacy   = ((Get-CatalogMemberValue $Manifest 'Legacy') -eq $true)
    Notice   = $(if ($notice -is [string]) { $notice.Trim() } else { '' })
  }
}

# Writes the manifest of a profile from its current content: the groups and policies of the manifest, in its order,
# followed by the profile's own policies that it does not list; the Baseline, Legacy and Notice are kept. The file is written as UTF-8
# with BOM (Windows PowerShell 5.1 needs it to read the accents of the Baseline) with the format of
# ConvertTo-ProfileManifestJson, only when its text changes. Used by tools\Update-Manifests.ps1: the tool never writes
# the manifests while it runs. Returns @{ Path; Changed; Unlisted }
function Sync-ProfileManifestFile {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfilePath,
    [Parameter()]
    [string]$CatalogPath = (Get-PolicyCatalogPath)
  )

  $list = Get-ProfilePolicyList -ProfilePath $ProfilePath -CatalogPath $CatalogPath
  $header = Get-ProfileManifestHeaderFields -Manifest $list.Manifest -DefaultName (Split-Path -Path $ProfilePath -Leaf)
  $text = ConvertTo-ProfileManifestJson -Name $header.Name -Baseline $header.Baseline -Legacy $header.Legacy -Notice $header.Notice -Groups @($list.Listed)
  $unlisted = Get-ProfileUnlistedPolicy -List $list

  $path = Join-Path $ProfilePath 'profile.manifest.json'
  $previous = if (Test-Path -LiteralPath $path -PathType Leaf) { [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8).TrimStart([char]0xFEFF) } else { $null }
  $changed = $previous -cne $text
  if ($changed) {
    [System.IO.File]::WriteAllText($path, $text, [System.Text.UTF8Encoding]::new($true))
  }
  return [PSCustomObject]@{ Path = $path; Changed = [bool]$changed; Unlisted = $unlisted }
}
