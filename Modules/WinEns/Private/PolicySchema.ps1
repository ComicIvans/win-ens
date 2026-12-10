###############################################################################
# PolicySchema.ps1
# Closed sets of values that the fields of a policy definition accept, the
# validation of a definition against them, and the metadata derived from a
# definition (whether it needs a restart, whether it applies to this computer).
# A policy that does not pass the validation is rejected when it is loaded
# (Invoke-Group 'Initialize') and by the tests of the shipped policies.
# This file does not depend on the rest of the module: the tools and the tests
# can dot-source it on its own.
###############################################################################

# Values accepted by each field. Optional fields are only checked when the policy defines them
$script:PolicySchema = @{
  Types             = @('Registry', 'Security', 'Service', 'Custom', 'FileSecurity', 'WindowsComponent', 'AuditSubcategory')
  # Registry value types that the registry policies can write (Microsoft.Win32.RegistryValueKind names)
  ValueKinds        = @('DWord', 'QWord', 'String', 'ExpandString', 'MultiString')
  # Comparison methods of each type. Service policies compare the start type and may restrict it with AllowedValues;
  # Custom policies compare their values themselves
  ComparisonMethods = @{
    Registry         = @('AllowedValues', 'GreaterOrEqual', 'LessOrEqual', 'ExactSet', 'Subset', 'NotEmpty')
    Security         = @('AllowedValues', 'GreaterOrEqual', 'LessOrEqual', 'PrivilegeSet')
    Service          = @('AllowedValues')
    # Discretionary ACL of a file or folder (SDDL), compared semantically
    FileSecurity     = @('SecurityDescriptor')
    # Absent: nothing that matches the pattern is installed. KeepOnly: only the listed optional features are enabled
    WindowsComponent = @('Absent', 'KeepOnly')
    # Inclusion setting of an advanced audit subcategory
    AuditSubcategory = @('AuditSetting')
  }
  # Areas of the security template that Invoke-SecurityTemplate can write
  SecurityAreas     = @('Privilege Rights', 'System Access', 'Event Audit', 'Registry Values', 'Kerberos Policy', 'System Log', 'Security Log', 'Application Log')
  # Situations in which applying the policy can cut off access to the computer or break something that is in use
  # (Resolve-AccessRiskPolicies). IrreversibleRemoval (components that the tool cannot reinstall) and SystemFileAcl
  # (permissions of system files that Windows servicing needs) are always reported when such a policy is planned
  AccessRisks       = @('RemoteDesktop', 'RemoteAccess', 'VirtualMachine', 'MicrosoftAccount', 'MobileBroadband', 'IrreversibleRemoval', 'SystemFileAcl')
  # Computers on which the policy has an effect
  AppliesTo         = @('All', 'DomainMember', 'DomainOrEntraMember', 'DomainController')
  # Origin of the expected value: the CLARA tool, the CCN-STIC guide of the profile or an extension of this tool
  Sources           = @('CLARA', 'Guía', 'Extensión')
  # Kinds of Windows components (WindowsComponent) and the comparison method each one uses
  ComponentKinds    = @{
    AppxPackage     = 'Absent'
    Capability      = 'Absent'
    OptionalFeature = 'KeepOnly'
  }
  # Modes of an object in the [File Security] area of a security template: 0 configure and propagate to the children,
  # 1 replace the permissions of the children, 2 do not allow the permissions to be replaced
  FileSecurityModes = @(0, 1, 2)
  # Expected values of an audit subcategory (AuditSetting), in the order of their numeric value (0 to 3)
  AuditSettings     = @('NoAuditing', 'Success', 'Failure', 'SuccessAndFailure')
  # Text of each audit setting in the reports, in the same order
  AuditSettingTexts = @('Sin auditoría', 'Aciertos', 'Errores', 'Aciertos y errores')
  # Access risk that each new type must declare, so that the operator always confirms its changes
  RequiredAccessRisks = @{
    FileSecurity     = 'SystemFileAcl'
    WindowsComponent = 'IrreversibleRemoval'
  }
}

# Value of an optional member of an object (PSCustomObject or dictionary), or $null. Arrays are returned whole
function Get-PolicySchemaMember {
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
  if ($value -is [System.Array]) { return , $value }
  return $value
}

# Whether an object (PSCustomObject or dictionary) has a member, whatever its value
function Test-PolicySchemaMember {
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

# Whether a value is an integer (an integer type, or text with only digits)
function Test-PolicySchemaInteger {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )
  if ($null -eq $Value -or $Value -is [bool]) { return $false }
  if ($Value -is [System.Collections.IEnumerable] -and $Value -isnot [string]) { return $false }
  return ("$Value".Trim() -match '\A-?\d+\z')
}

# Whether a value is a list of non-empty texts with at least one element (a single text counts as a list of one)
function Test-PolicySchemaTextList {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )
  if ($null -eq $Value -or $Value -is [System.Collections.IDictionary]) { return $false }
  if ($Value -is [string]) { return ($Value.Trim() -ne '') }
  if ($Value -isnot [System.Collections.IEnumerable]) { return $false }
  $count = 0
  foreach ($item in $Value) {
    if ($item -isnot [string] -or $item.Trim() -eq '') { return $false }
    $count++
  }
  return ($count -gt 0)
}

# Whether a text is a discretionary ACL in SDDL ('D:' followed by its flags and ACEs) that Windows can read
function Test-PolicySchemaDaclSddl {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )
  if ($Value -isnot [string] -or -not $Value.StartsWith('D:', [System.StringComparison]::Ordinal)) { return $false }
  try {
    $null = New-Object System.Security.AccessControl.RawSecurityDescriptor -ArgumentList $Value
    return $true
  }
  catch {
    return $false
  }
}

# Problems of the fields of the policy types added in 3.0.0 (FileSecurity, WindowsComponent, AuditSubcategory)
function Get-PolicySchemaTypeProblem {
  param(
    [Parameter(Mandatory = $true)]
    [object]$PolicyMeta,
    [Parameter(Mandatory = $true)]
    [string]$Type,
    [Parameter()]
    [string]$Method = ''
  )

  $problems = New-Object System.Collections.Generic.List[string]
  foreach ($name in @('Name', 'Description')) {
    $value = Get-PolicySchemaMember $PolicyMeta $name
    if ($value -isnot [string] -or $value.Trim() -eq '') {
      $problems.Add("El campo '$name' debe ser un texto no vacío.")
    }
  }
  # The confirmation of the operator (Resolve-AccessRiskPolicies) depends only on this tag
  $requiredRisk = $script:PolicySchema.RequiredAccessRisks[$Type]
  if ($requiredRisk -and "$(Get-PolicySchemaMember $PolicyMeta 'AccessRisk')" -cne $requiredRisk) {
    $problems.Add("Las políticas de tipo $Type deben declarar AccessRisk = '$requiredRisk', para que se pida confirmación antes de aplicarlas.")
  }
  $expected = Get-PolicySchemaMember $PolicyMeta 'ExpectedValue'

  switch ($Type) {
    'FileSecurity' {
      $path = Get-PolicySchemaMember $PolicyMeta 'Path'
      if ($path -isnot [string] -or $path.Trim() -eq '') {
        $problems.Add("El campo 'Path' debe ser la ruta del archivo o la carpeta (texto no vacío).")
      }
      $mode = Get-PolicySchemaMember $PolicyMeta 'Mode'
      if (-not (Test-PolicySchemaInteger $mode) -or $script:PolicySchema.FileSecurityModes -notcontains [long]"$mode") {
        $problems.Add("El campo 'Mode' debe ser uno de estos números: $($script:PolicySchema.FileSecurityModes -join ', ').")
      }
      if (-not (Test-PolicySchemaDaclSddl $expected)) {
        $problems.Add("El valor esperado debe ser una DACL en formato SDDL que empiece por 'D:'.")
      }
    }
    'WindowsComponent' {
      $kind = "$(Get-PolicySchemaMember $PolicyMeta 'Kind')"
      $kinds = @($script:PolicySchema.ComponentKinds.Keys | Sort-Object)
      if ($kinds -cnotcontains $kind) {
        $problems.Add("Tipo de componente '$kind' no válido. Valores admitidos: $($kinds -join ', ').")
        break
      }
      $kindMethod = $script:PolicySchema.ComponentKinds[$kind]
      if ($Method -and $Method -cne $kindMethod) {
        $problems.Add("Los componentes de tipo '$kind' se comparan con el método '$kindMethod', no con '$Method'.")
      }
      if ($kindMethod -eq 'Absent') {
        $pattern = Get-PolicySchemaMember $PolicyMeta 'Pattern'
        if ($pattern -isnot [string] -or $pattern.Trim() -eq '') {
          $problems.Add("El campo 'Pattern' debe ser el patrón (texto no vacío) de los nombres que se eliminan.")
        }
        if ($expected -isnot [string] -or $expected -cne 'Absent') {
          $problems.Add("El valor esperado de un componente de tipo '$kind' debe ser 'Absent'.")
        }
      }
      elseif (-not (Test-PolicySchemaTextList $expected)) {
        $problems.Add("El valor esperado de un componente de tipo '$kind' debe ser la lista (textos no vacíos) de las características que se mantienen.")
      }
    }
    'AuditSubcategory' {
      $guid = Get-PolicySchemaMember $PolicyMeta 'SubcategoryGuid'
      if ($guid -isnot [string] -or $guid -notmatch '\A\{[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}\}\z') {
        $problems.Add("El campo 'SubcategoryGuid' debe ser el GUID de la subcategoría entre llaves, por ejemplo '{0CCE923F-69AE-11D9-BED3-505054503030}'.")
      }
      if ($expected -isnot [string] -or $script:PolicySchema.AuditSettings -cnotcontains $expected) {
        $problems.Add("Valor esperado '$expected' no válido para una subcategoría de auditoría. Valores admitidos: $($script:PolicySchema.AuditSettings -join ', ').")
      }
    }
  }
  return , $problems.ToArray()
}

# Validates the definition of a policy against the closed sets of $script:PolicySchema. Returns the list of problems
# (Spanish text, one per problem); an empty list means that the definition is valid. It does not check the fields
# that Test-ObjectStructure already checks (presence and type of the fields of the template of each type)
function Test-PolicyDefinitionSchema {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$PolicyMeta
  )

  $problems = New-Object System.Collections.Generic.List[string]
  if ($null -eq $PolicyMeta) {
    $problems.Add('El objeto de metadatos de la política no está definido.')
    return , $problems.ToArray()
  }

  $type = "$(Get-PolicySchemaMember $PolicyMeta 'Type')"
  if ($script:PolicySchema.Types -cnotcontains $type) {
    $problems.Add("Tipo de política '$type' no válido. Valores admitidos: $($script:PolicySchema.Types -join ', ').")
    return , $problems.ToArray()
  }

  # Comparison method of the type. Custom policies compare their values themselves
  $method = Get-PolicySchemaMember $PolicyMeta 'ComparisonMethod'
  $hasMethod = $null -ne $method -and "$method" -ne ''
  if ($type -ne 'Custom') {
    $methods = @($script:PolicySchema.ComparisonMethods[$type])
    if ($type -eq 'Service') {
      if ($hasMethod -and $methods -cnotcontains "$method") {
        $problems.Add("Método de comparación '$method' no válido para una política de tipo Service. Valores admitidos: $($methods -join ', ') (o ninguno).")
      }
    }
    elseif (-not $hasMethod -or $methods -cnotcontains "$method") {
      $problems.Add("Método de comparación '$method' no válido para una política de tipo $type. Valores admitidos: $($methods -join ', ').")
    }
  }

  # Allowed values: required by the method AllowedValues, never empty
  if ($hasMethod -and "$method" -ceq 'AllowedValues' -and $type -ne 'Custom') {
    $allowedValues = Get-PolicySchemaMember $PolicyMeta 'AllowedValues'
    if ($null -eq $allowedValues -or @($allowedValues).Count -eq 0) {
      $problems.Add("El método de comparación 'AllowedValues' requiere una lista 'AllowedValues' con al menos un valor.")
    }
  }

  if ($type -eq 'Registry') {
    $valueKind = "$(Get-PolicySchemaMember $PolicyMeta 'ValueKind')"
    if ($script:PolicySchema.ValueKinds -cnotcontains $valueKind) {
      $problems.Add("Tipo de valor de registro '$valueKind' no válido. Valores admitidos: $($script:PolicySchema.ValueKinds -join ', ').")
    }
  }

  if ($type -eq 'Security') {
    $area = "$(Get-PolicySchemaMember $PolicyMeta 'Area')"
    if ($script:PolicySchema.SecurityAreas -cnotcontains $area) {
      $problems.Add("Área de seguridad '$area' no válida. Valores admitidos: $($script:PolicySchema.SecurityAreas -join ', ').")
    }
  }

  # Types added in 3.0.0: their required fields are checked here, so that a definition does not depend on a template
  if ($type -in @('FileSecurity', 'WindowsComponent', 'AuditSubcategory')) {
    foreach ($problem in (Get-PolicySchemaTypeProblem -PolicyMeta $PolicyMeta -Type $type -Method "$method")) { $problems.Add($problem) }
  }

  # The key of the value must exist: the policy never creates it (machine registry policies only)
  if (Test-PolicySchemaMember $PolicyMeta 'RequireExistingKey') {
    $requireKey = Get-PolicySchemaMember $PolicyMeta 'RequireExistingKey'
    if ($requireKey -isnot [bool]) {
      $problems.Add("El campo 'RequireExistingKey' debe ser `$true o `$false.")
    }
    elseif ($type -ne 'Registry') {
      $problems.Add("El campo 'RequireExistingKey' solo se admite en las políticas de tipo Registry.")
    }
    elseif ("$(Get-PolicySchemaMember $PolicyMeta 'Path')" -match '\AHKCU:') {
      $problems.Add("El campo 'RequireExistingKey' no se admite en las rutas HKCU (configuración de los usuarios).")
    }
  }

  # Optional fields with a closed set of values
  foreach ($field in @(
      @{ Name = 'AccessRisk'; Values = $script:PolicySchema.AccessRisks }
      @{ Name = 'AppliesTo'; Values = $script:PolicySchema.AppliesTo }
      @{ Name = 'Source'; Values = $script:PolicySchema.Sources }
    )) {
    # $null (or empty) means that the policy does not use the field: a Custom policy may set AccessRisk at runtime
    $value = Get-PolicySchemaMember $PolicyMeta $field.Name
    if ($null -eq $value -or ($value -is [string] -and $value -eq '')) { continue }
    if ($value -isnot [string] -or $field.Values -cnotcontains $value) {
      $problems.Add("Valor '$value' no válido para '$($field.Name)'. Valores admitidos: $($field.Values -join ', ').")
    }
  }

  # Optional text fields
  foreach ($name in @('Reference', 'ConfigValueKey')) {
    if (-not (Test-PolicySchemaMember $PolicyMeta $name)) { continue }
    $value = Get-PolicySchemaMember $PolicyMeta $name
    if ($value -isnot [string] -or "$value".Trim() -eq '') {
      $problems.Add("El campo '$name' debe ser un texto no vacío.")
    }
  }

  # Explicit restart requirement (otherwise it is derived from the type of the policy)
  if ((Test-PolicySchemaMember $PolicyMeta 'RequiresRestart') -and (Get-PolicySchemaMember $PolicyMeta 'RequiresRestart') -isnot [bool]) {
    $problems.Add("El campo 'RequiresRestart' debe ser `$true o `$false.")
  }

  # Identities that may be present in addition to the expected ones: only for the method PrivilegeSet
  if (Test-PolicySchemaMember $PolicyMeta 'ToleratedValues') {
    $tolerated = Get-PolicySchemaMember $PolicyMeta 'ToleratedValues'
    if ("$method" -cne 'PrivilegeSet') {
      $problems.Add("El campo 'ToleratedValues' solo se admite con el método de comparación 'PrivilegeSet'.")
    }
    elseif ($null -eq $tolerated -or @(@($tolerated) | Where-Object { $_ -isnot [string] -or "$_".Trim() -eq '' }).Count -gt 0) {
      $problems.Add("El campo 'ToleratedValues' debe ser una lista de identidades (textos no vacíos).")
    }
  }

  # Range of Windows builds in which the policy applies
  $buildBounds = @{}
  foreach ($name in @('MinBuild', 'MaxBuild')) {
    if (-not (Test-PolicySchemaMember $PolicyMeta $name)) { continue }
    $value = Get-PolicySchemaMember $PolicyMeta $name
    if (-not (Test-PolicySchemaInteger $value) -or [long]"$value" -lt 1) {
      $problems.Add("El campo '$name' debe ser un número de compilación de Windows (entero positivo).")
    }
    else {
      $buildBounds[$name] = [long]"$value"
    }
  }
  if ($buildBounds.ContainsKey('MinBuild') -and $buildBounds.ContainsKey('MaxBuild') -and $buildBounds['MinBuild'] -gt $buildBounds['MaxBuild']) {
    $problems.Add("'MinBuild' ($($buildBounds['MinBuild'])) no puede ser mayor que 'MaxBuild' ($($buildBounds['MaxBuild'])).")
  }

  return , $problems.ToArray()
}

# Whether the value of a policy only takes effect after a restart (or, for the settings of the users, a new logon).
# An explicit RequiresRestart field in the definition wins; otherwise it is derived from the type of the policy:
# services, user rights (Privilege Rights), User Account Control (EnableLUA), the settings of the users (HKCU) and the
# optional features of Windows that are disabled (WindowsComponent of kind OptionalFeature)
function Get-PolicyRequiresRestart {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$PolicyMeta
  )
  if ($null -eq $PolicyMeta) { return $false }
  $explicit = Get-PolicySchemaMember $PolicyMeta 'RequiresRestart'
  if ($explicit -is [bool]) { return $explicit }

  switch ("$(Get-PolicySchemaMember $PolicyMeta 'Type')") {
    'Service' { return $true }
    'Security' { return ("$(Get-PolicySchemaMember $PolicyMeta 'Area')" -eq 'Privilege Rights') }
    'Registry' {
      $path = "$(Get-PolicySchemaMember $PolicyMeta 'Path')"
      if ($path -match '\AHKCU:') { return $true }
      return ($path -match '\\Policies\\System\\?\z' -and "$(Get-PolicySchemaMember $PolicyMeta 'Property')" -eq 'EnableLUA')
    }
    'WindowsComponent' { return ("$(Get-PolicySchemaMember $PolicyMeta 'Kind')" -eq 'OptionalFeature') }
  }
  return $false
}

# Spanish text of an audit setting (AuditSetting) for the reports. Accepts the numeric value (0 none, 1 success,
# 2 failure, 3 both), the word of the definitions ('SuccessAndFailure'...) or the Spanish text itself, so that it can be
# applied more than once. Returns $null for any other value
function Get-PolicySchemaAuditText {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )
  if ($null -eq $Value -or $Value -is [bool]) { return $null }
  if (Test-PolicySchemaInteger $Value) {
    $number = [long]"$Value"
    if ($number -ge 0 -and $number -lt $script:PolicySchema.AuditSettingTexts.Count) { return $script:PolicySchema.AuditSettingTexts[$number] }
    return $null
  }
  if ($Value -isnot [string]) { return $null }
  $text = $Value.Trim()
  for ($i = 0; $i -lt $script:PolicySchema.AuditSettings.Count; $i++) {
    if ($script:PolicySchema.AuditSettings[$i] -ieq $text -or $script:PolicySchema.AuditSettingTexts[$i] -ieq $text) {
      return $script:PolicySchema.AuditSettingTexts[$i]
    }
  }
  return $null
}

# Value of a policy of the types added in 3.0.0 as the reports show it (the expected value with -Role Expected, the
# current value with -Role Current):
# - AuditSetting: the Spanish text of the setting (Get-PolicySchemaAuditText);
# - Absent: the expected 'Absent' is shown as '(ninguno)', since nothing that matches the pattern may be installed;
# - Absent and KeepOnly: the items of a list (texts, or objects with a Name) are returned as texts.
# With -AsText, the lists of Absent and KeepOnly are joined with ', ' ('(ninguno)' when they are empty) and the
# expected list of KeepOnly is shown as 'Solo: <features>'. Any other value, or the values of the other methods, are
# returned as they are
function ConvertTo-PolicySchemaDisplayValue {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$PolicyMeta,
    [Parameter()]
    [AllowNull()]
    [object]$Value,
    [Parameter()]
    [ValidateSet('Expected', 'Current')]
    [string]$Role = 'Current',
    [Parameter()]
    [switch]$AsText
  )
  $method = "$(Get-PolicySchemaMember $PolicyMeta 'ComparisonMethod')"
  if ($method -ceq 'AuditSetting') {
    $auditText = Get-PolicySchemaAuditText $Value
    if ($null -ne $auditText) { return $auditText }
  }
  elseif ($method -ceq 'Absent' -or $method -ceq 'KeepOnly') {
    if ($Role -eq 'Expected' -and $method -ceq 'Absent' -and $Value -is [string] -and $Value -ceq 'Absent') { return '(ninguno)' }
    if ($Value -is [System.Collections.IEnumerable] -and $Value -isnot [string] -and $Value -isnot [System.Collections.IDictionary]) {
      $items = New-Object System.Collections.Generic.List[string]
      foreach ($item in $Value) {
        if ($null -eq $item) { continue }
        $itemName = Get-PolicySchemaMember $item 'Name'
        if (($item -is [System.Collections.IDictionary] -or $item -is [System.Management.Automation.PSCustomObject]) -and $null -ne $itemName) { $items.Add("$itemName") }
        else { $items.Add("$item") }
      }
      if (-not $AsText) { return , $items.ToArray() }
      if ($items.Count -eq 0) { return '(ninguno)' }
      if ($Role -eq 'Expected' -and $method -ceq 'KeepOnly') { return "Solo: $($items -join ', ')" }
      return ($items -join ', ')
    }
  }
  # Lists (also of one element or empty) are returned as they are, not unrolled
  if ($Value -is [System.Collections.IEnumerable] -and $Value -isnot [string] -and $Value -isnot [System.Collections.IDictionary]) { return , $Value }
  return $Value
}

# Reason why a policy does not apply to this computer, or $null when it applies (or when it cannot be known):
# - MinBuild / MaxBuild: the build of Windows is outside the range of the policy;
# - AppliesTo 'DomainMember': the computer is not joined to a domain;
# - AppliesTo 'DomainOrEntraMember': the computer is joined neither to a domain nor to Microsoft Entra ID;
# - AppliesTo 'DomainController': the computer is not a domain controller.
# -System is the information of Invoke-SystemChecks (Version.Build, Version.ProductType, Management.Domain and
# Management.EntraJoined). Without
# it (for example, when restoring) nothing is reported as not applicable
function Get-PolicyNotApplicableReason {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$PolicyMeta,
    [Parameter()]
    [AllowNull()]
    [object]$System
  )
  if ($null -eq $PolicyMeta -or $null -eq $System) { return $null }

  $version = Get-PolicySchemaMember $System 'Version'
  $build = Get-PolicySchemaMember $version 'Build'
  if (Test-PolicySchemaInteger $build) {
    $currentBuild = [long]"$build"
    $minBuild = Get-PolicySchemaMember $PolicyMeta 'MinBuild'
    $maxBuild = Get-PolicySchemaMember $PolicyMeta 'MaxBuild'
    if (((Test-PolicySchemaInteger $minBuild) -and $currentBuild -lt [long]"$minBuild") -or
      ((Test-PolicySchemaInteger $maxBuild) -and $currentBuild -gt [long]"$maxBuild")) {
      return 'No aplica en esta versión de Windows'
    }
  }

  $appliesTo = "$(Get-PolicySchemaMember $PolicyMeta 'AppliesTo')"
  if ($appliesTo -eq 'DomainOrEntraMember') {
    $management = Get-PolicySchemaMember $System 'Management'
    if ($null -eq $management) { return $null }
    $domain = "$(Get-PolicySchemaMember $management 'Domain')"
    if (-not $domain -and -not [bool](Get-PolicySchemaMember $management 'EntraJoined')) { return 'Sin efecto en equipo independiente' }
    return $null
  }
  if ($appliesTo -eq 'DomainMember' -or $appliesTo -eq 'DomainController') {
    $management = Get-PolicySchemaMember $System 'Management'
    if ($null -eq $management) { return $null }
    $domain = "$(Get-PolicySchemaMember $management 'Domain')"
    if (-not $domain) { return 'Sin efecto en equipo independiente' }
    if ($appliesTo -eq 'DomainController') {
      # Win32_OperatingSystem.ProductType: 1 = workstation, 2 = domain controller, 3 = server
      $productType = Get-PolicySchemaMember $version 'ProductType'
      if ((Test-PolicySchemaInteger $productType) -and [long]"$productType" -ne 2) {
        return 'Sin efecto: el equipo no es un controlador de dominio'
      }
    }
  }
  return $null
}
