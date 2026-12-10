###############################################################################
# Policy.WindowsComponent.ps1
# Execution of Windows component policies: removal of Microsoft Store apps
# (Kind 'AppxPackage': provisioned packages and packages installed for any
# user), of optional capabilities (Kind 'Capability') and disabling of the
# optional features that are not in a keep list (Kind 'OptionalFeature').
# Removals cannot be undone by the tool: restoring only reports what is missing
# as a manual action.
# The Appx and DISM cmdlets are only called by Read-WindowsComponentInventory and
# Remove-WindowsComponentItem, after checking that they exist.
###############################################################################

# Template for WindowsComponentPolicyMeta. It lives here, next to the type, because Invoke-Group finds it by name
# ("<Type>PolicyMetaTemplate", see Templates.ps1). Pattern is not listed: OptionalFeature policies do not have it.
# ExpectedValue is a text ('Absent') or a list (the keep list), so its type is not checked
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$WindowsComponentPolicyMetaTemplate = [PSCustomObject]@{
  Name             = ''
  Description      = ''
  Type             = 'WindowsComponent'
  Kind             = ''
  ExpectedValue    = $null
  ComparisonMethod = ''
}

# Inventory of the components read in this execution, by Kind. Reading the Appx packages, the capabilities and the
# features takes seconds and every policy of a kind uses the same list, so it is read once per execution of a profile
# (see Get-WindowsComponentInventory) and cleared after every removal
$script:WindowsComponentCache = $null

# Scopes of the items of each kind, as they are written in the backups
function Get-WindowsComponentScope {
  param(
    [Parameter()]
    [AllowNull()]
    [string]$Kind
  )
  switch ($Kind) {
    'AppxPackage' { return , @('Provisioned', 'Installed') }
    'Capability' { return , @('Capability') }
    'OptionalFeature' { return , @('Feature') }
    default { throw "Tipo de componente '$Kind' no válido (campo Kind). Valores admitidos: AppxPackage, Capability, OptionalFeature." }
  }
}

# Spanish label of the scope of an item, for the messages (the same words as the restore summary of Cli.ps1)
function Get-WindowsComponentScopeLabel {
  param(
    [Parameter()]
    [AllowNull()]
    [string]$Scope
  )
  switch ($Scope) {
    'Provisioned' { return 'aprovisionado' }
    'Installed' { return 'instalado' }
    'Capability' { return 'capacidad' }
    'Feature' { return 'característica' }
    default { return "$Scope" }
  }
}

# Text of a list of items for the messages: 'Name (scope), Name (scope)'
function Format-WindowsComponentItem {
  param(
    [Parameter()]
    [AllowNull()]
    [AllowEmptyCollection()]
    [object[]]$Items
  )
  $texts = @(foreach ($item in @($Items)) {
      if ($null -eq $item) { continue }
      "$(Get-PropertyValue $item 'Name') ($(Get-WindowsComponentScopeLabel "$(Get-PropertyValue $item 'Scope')"))"
    })
  return ($texts -join ', ')
}

# Names of a list of items without repetitions (case-insensitive), in their order. A provisioned package and the same
# package installed for the users usually have the same name
function Get-WindowsComponentItemName {
  param(
    [Parameter()]
    [AllowNull()]
    [AllowEmptyCollection()]
    [object[]]$Items
  )
  $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
  $names = New-Object System.Collections.Generic.List[string]
  foreach ($item in @($Items)) {
    if ($null -eq $item) { continue }
    $name = "$(Get-PropertyValue $item 'Name')"
    if ($name -and $seen.Add($name)) { $names.Add($name) }
  }
  return , $names.ToArray()
}

# Keep list of an OptionalFeature policy: the features that may stay enabled. A PolicyExceptions Value replaces it: the
# engine has already written it into ExpectedValue when the policy was loaded (Resolve-PolicyException). That value may
# arrive as a text (a list of one element is unrolled) or as $null (an empty list), so both are accepted when the
# policy has an exception with a value. Returns a list of texts or throws
function Get-WindowsComponentKeepList {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )
  $expected = Get-PropertyValue $PolicyMeta 'ExpectedValue'
  if ($null -eq $expected) {
    $exception = Get-PropertyValue $PolicyMeta 'Exception'
    if ($null -ne $exception -and [bool](Get-PropertyValue $exception 'HasValue')) { return , [string[]]@() }
    throw "La política no define la lista de características de Windows que se mantienen activadas (ExpectedValue)."
  }
  # Assigned first: @() around the call would wrap the returned list in another array
  $tokens = Get-PolicyValueToken -Source $expected
  return , [string[]]@($tokens)
}

# Checks the fields of a WindowsComponent policy that decide what is removed, so that a wrong definition never removes
# more than intended: the kind, its comparison method, and a pattern that names something (not only wildcards, which
# would match every app or capability). Throws a Spanish message
function Assert-WindowsComponentDefinition {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )
  $kind = "$(Get-PropertyValue $PolicyMeta 'Kind')"
  $null = Get-WindowsComponentScope -Kind $kind
  $method = "$(Get-PropertyValue $PolicyMeta 'ComparisonMethod')"
  $expectedMethod = if ($kind -eq 'OptionalFeature') { 'KeepOnly' } else { 'Absent' }
  if ($method -cne $expectedMethod) {
    throw "El método de comparación '$method' no es válido para los componentes de tipo '$kind': debe ser '$expectedMethod'."
  }
  if ($kind -eq 'OptionalFeature') {
    $null = Get-WindowsComponentKeepList -PolicyMeta $PolicyMeta
    return
  }
  $pattern = "$(Get-PropertyValue $PolicyMeta 'Pattern')".Trim()
  if (-not $pattern -or $pattern -notmatch '[^\*\?\s]') {
    throw "El patrón '$pattern' (campo Pattern) no es válido: debe identificar componentes concretos y no solo contener comodines."
  }
}

# Commands that a kind needs and that are not available in this session (empty list when all of them exist)
function Get-WindowsComponentMissingCommand {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Kind
  )
  switch ($Kind) {
    'AppxPackage' { $names = @('Get-AppxProvisionedPackage', 'Get-AppxPackage', 'Remove-AppxProvisionedPackage', 'Remove-AppxPackage') }
    'Capability' { $names = @('Get-WindowsCapability', 'Remove-WindowsCapability') }
    'OptionalFeature' { $names = @('Get-WindowsOptionalFeature', 'Disable-WindowsOptionalFeature') }
    default { $names = @() }
  }
  $missing = @(foreach ($name in $names) {
      if (-not (Get-Command -Name $name -ErrorAction SilentlyContinue)) { $name }
    })
  return , $missing
}

# Reads the components of a kind from the system. Returns an object with the fields the policies use, never the
# objects of the cmdlets:
#   AppxPackage: @{ Provisioned = @(@{ Name; FullName }); Installed = @(@{ Name; FullName; NonRemovable; SignatureKind }) }
#   Capability / OptionalFeature: @{ Items = @(@{ Name; State }) }
# Throws a Spanish message if the list cannot be read
function Read-WindowsComponentInventory {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Kind
  )
  $hint = 'Si el error indica que la operación no es compatible con esta plataforma, ejecuta la herramienta con Windows PowerShell 5.1.'
  switch ($Kind) {
    'AppxPackage' {
      try {
        $provisioned = @(Get-AppxProvisionedPackage -Online -ErrorAction Stop | ForEach-Object {
            [PSCustomObject]@{ Name = "$(Get-PropertyValue $_ 'DisplayName')"; FullName = "$(Get-PropertyValue $_ 'PackageName')" }
          })
        $installed = @(Get-AppxPackage -AllUsers -ErrorAction Stop | ForEach-Object {
            [PSCustomObject]@{
              Name          = "$(Get-PropertyValue $_ 'Name')"
              FullName      = "$(Get-PropertyValue $_ 'PackageFullName')"
              NonRemovable  = [bool](Get-PropertyValue $_ 'NonRemovable')
              SignatureKind = "$(Get-PropertyValue $_ 'SignatureKind')"
            }
          })
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        throw "No se ha podido leer la lista de aplicaciones de Windows (Appx): $_ $hint"
      }
      return [PSCustomObject]@{ Provisioned = $provisioned; Installed = $installed }
    }
    'Capability' {
      try {
        $items = @(Get-WindowsCapability -Online -ErrorAction Stop | ForEach-Object {
            [PSCustomObject]@{ Name = "$(Get-PropertyValue $_ 'Name')"; State = "$(Get-PropertyValue $_ 'State')" }
          })
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        throw "No se ha podido leer la lista de capacidades de Windows: $_ $hint"
      }
      return [PSCustomObject]@{ Items = $items }
    }
    'OptionalFeature' {
      try {
        $items = @(Get-WindowsOptionalFeature -Online -ErrorAction Stop | ForEach-Object {
            [PSCustomObject]@{ Name = "$(Get-PropertyValue $_ 'FeatureName')"; State = "$(Get-PropertyValue $_ 'State')" }
          })
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        throw "No se ha podido leer la lista de características de Windows: $_ $hint"
      }
      return [PSCustomObject]@{ Items = $items }
    }
    default { throw "Tipo de componente '$Kind' no válido (campo Kind)." }
  }
}

# Forgets the components read in this execution, so that the next check reads them again
function Clear-WindowsComponentCache {
  $script:WindowsComponentCache = $null
}

# Inventory of a kind (Read-WindowsComponentInventory), read once per execution. Throws when the cmdlets of the kind
# are not available or the list cannot be read
function Get-WindowsComponentInventory {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Kind
  )
  # The cache belongs to one execution of a profile: the run information object and its profile object (a new one for
  # every profile executed, also when the interactive menu runs another action after a cancelled one)
  $profileRun = Get-PropertyValue $script:Info 'Profile'
  $cache = $script:WindowsComponentCache
  if ($null -eq $cache -or -not [object]::ReferenceEquals($cache.Owner, $script:Info) -or -not [object]::ReferenceEquals($cache.Run, $profileRun)) {
    $cache = [PSCustomObject]@{ Owner = $script:Info; Run = $profileRun; Items = @{} }
    $script:WindowsComponentCache = $cache
  }
  if ($cache.Items.ContainsKey($Kind)) { return $cache.Items[$Kind] }

  # Assigned first: @() around the call would wrap the returned list in another array
  $missingList = Get-WindowsComponentMissingCommand -Kind $Kind
  $missing = @(@($missingList) | Where-Object { $null -ne $_ })
  if ($missing.Count -gt 0) {
    throw "No se pueden comprobar los componentes de Windows porque faltan los comandos $($missing -join ', ') (módulos Appx y DISM de Windows). En versiones antiguas de Windows 10, ejecuta la herramienta con Windows PowerShell 5.1."
  }
  $inventory = Read-WindowsComponentInventory -Kind $Kind
  $cache.Items[$Kind] = $inventory
  return $inventory
}

# Current state of a WindowsComponent policy, from the inventory of its kind:
#   Removable: items the Set action removes (@{ Scope; Name; FullName }); empty when the policy complies
#   Protected: names of the Appx packages that match the pattern but Windows does not allow to remove (NonRemovable,
#              or signed as part of the system): they are reported and never removed
#   Present:   every item of the policy that is present, before applying the keep list and the exclusions above
#              (@{ Scope; Name }): restoring uses it to find what was removed and is still missing
# Throws if the definition is not valid or the components cannot be read
function Get-WindowsComponentState {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )
  Assert-WindowsComponentDefinition -PolicyMeta $PolicyMeta
  $kind = "$(Get-PropertyValue $PolicyMeta 'Kind')"
  $inventory = Get-WindowsComponentInventory -Kind $kind

  $removable = New-Object System.Collections.Generic.List[object]
  $protected = New-Object System.Collections.Generic.List[string]
  $present = New-Object System.Collections.Generic.List[object]
  $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)

  switch ($kind) {
    'AppxPackage' {
      $pattern = "$(Get-PropertyValue $PolicyMeta 'Pattern')".Trim()
      # Get-PropertyValue returns an array as one object: it is assigned first, then enumerated
      $provisioned = Get-PropertyValue $inventory 'Provisioned'
      foreach ($package in @($provisioned)) {
        if ($null -eq $package -or "$($package.Name)" -notlike $pattern) { continue }
        if (-not $seen.Add("Provisioned|$($package.FullName)")) { continue }
        $present.Add([PSCustomObject]@{ Scope = 'Provisioned'; Name = "$($package.Name)" })
        $removable.Add([PSCustomObject]@{ Scope = 'Provisioned'; Name = "$($package.Name)"; FullName = "$($package.FullName)" })
      }
      $installed = Get-PropertyValue $inventory 'Installed'
      foreach ($package in @($installed)) {
        if ($null -eq $package -or "$($package.Name)" -notlike $pattern) { continue }
        if (-not $seen.Add("Installed|$($package.FullName)")) { continue }
        $present.Add([PSCustomObject]@{ Scope = 'Installed'; Name = "$($package.Name)" })
        if ([bool](Get-PropertyValue $package 'NonRemovable') -or "$(Get-PropertyValue $package 'SignatureKind')" -eq 'System') {
          if (-not ($protected -contains "$($package.Name)")) { $protected.Add("$($package.Name)") }
          continue
        }
        $removable.Add([PSCustomObject]@{ Scope = 'Installed'; Name = "$($package.Name)"; FullName = "$($package.FullName)" })
      }
    }
    'Capability' {
      $pattern = "$(Get-PropertyValue $PolicyMeta 'Pattern')".Trim()
      $capabilities = Get-PropertyValue $inventory 'Items'
      foreach ($capability in @($capabilities)) {
        # Only installed capabilities: 'UninstallPending' (removed, waiting for a restart) is already done
        if ($null -eq $capability -or "$($capability.Name)" -notlike $pattern -or "$($capability.State)" -ne 'Installed') { continue }
        if (-not $seen.Add("Capability|$($capability.Name)")) { continue }
        $present.Add([PSCustomObject]@{ Scope = 'Capability'; Name = "$($capability.Name)" })
        $removable.Add([PSCustomObject]@{ Scope = 'Capability'; Name = "$($capability.Name)"; FullName = "$($capability.Name)" })
      }
    }
    'OptionalFeature' {
      $keep = Get-WindowsComponentKeepList -PolicyMeta $PolicyMeta
      $features = Get-PropertyValue $inventory 'Items'
      foreach ($feature in @($features)) {
        # Only enabled features: 'DisablePending' (disabled, waiting for a restart) is already done
        if ($null -eq $feature -or "$($feature.State)" -ne 'Enabled' -or -not "$($feature.Name)") { continue }
        if (-not $seen.Add("Feature|$($feature.Name)")) { continue }
        $present.Add([PSCustomObject]@{ Scope = 'Feature'; Name = "$($feature.Name)" })
        # -contains compares strings case-insensitively
        if ($keep -contains "$($feature.Name)") { continue }
        $removable.Add([PSCustomObject]@{ Scope = 'Feature'; Name = "$($feature.Name)"; FullName = "$($feature.Name)" })
      }
    }
  }

  return [PSCustomObject]@{
    Removable = $removable.ToArray()
    Protected = $protected.ToArray()
    Present   = $present.ToArray()
  }
}

# Removes one item: deprovisions or uninstalls an Appx package, removes a capability or disables a feature (without
# restarting). Throws if the cmdlet fails
function Remove-WindowsComponentItem {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$Item
  )
  $fullName = "$(Get-PropertyValue $Item 'FullName')"
  if (-not $fullName) { throw "El componente no tiene nombre." }
  switch ("$(Get-PropertyValue $Item 'Scope')") {
    'Provisioned' { $null = Remove-AppxProvisionedPackage -Online -PackageName $fullName -ErrorAction Stop }
    'Installed' { $null = Remove-AppxPackage -Package $fullName -AllUsers -ErrorAction Stop }
    'Capability' { $null = Remove-WindowsCapability -Online -Name $fullName -ErrorAction Stop }
    'Feature' { $null = Disable-WindowsOptionalFeature -Online -FeatureName $fullName -NoRestart -ErrorAction Stop }
    default { throw "Ámbito de componente '$(Get-PropertyValue $Item 'Scope')' no válido." }
  }
}

# Expected value passed to the results table: 'Absent' for apps and capabilities, the keep list for features (always a
# list, also when an exception value arrived unrolled). Show-TableRow turns them into the text of the reports
# ('(ninguno)', 'Solo: <features>', see ConvertTo-PolicySchemaDisplayValue)
function Get-WindowsComponentReportedExpected {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )
  if ("$(Get-PropertyValue $PolicyMeta 'Kind')" -ne 'OptionalFeature') {
    return (Get-PropertyValue $PolicyMeta 'ExpectedValue')
  }
  try {
    $keep = Get-WindowsComponentKeepList -PolicyMeta $PolicyMeta
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    return (Get-PropertyValue $PolicyMeta 'ExpectedValue')
  }
  return , [string[]]@($keep)
}

# True when the execution is a simulation of the Set action (-Simulate): nothing is removed, only listed
function Test-WindowsComponentSimulation {
  return ((Get-PropertyValue $script:Info 'Action') -eq 'Set' -and [bool](Get-PropertyValue $script:Info 'WhatIf'))
}

# Builds the backup entry (format 3) of a WindowsComponent policy from the state read by Initialize: what the Set action
# is going to remove. Exists is $false when nothing removable was present (Value is then an empty list)
function New-WindowsComponentBackupEntry {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )
  # Get-PropertyValue returns an array as one object: it is assigned first, then enumerated
  $removable = Get-PropertyValue $PolicyMeta 'RemovableItems'
  $values = @(foreach ($item in @($removable)) {
      if ($null -eq $item) { continue }
      [ordered]@{ Scope = "$($item.Scope)"; Name = "$($item.Name)"; FullName = "$($item.FullName)" }
    })
  return [ordered]@{
    WinEnsBackupEntry = 3
    Exists            = ($values.Count -gt 0)
    Value             = [object[]]$values
  }
}

# Reads the backup entry of a WindowsComponent policy: @{ WinEnsBackupEntry = 3; Exists; Value = @(@{ Scope; Name;
# FullName }) }. After the JSON round trip Value may be $null (empty list), one object or a list. Returns
# @{ Exists; Items = @(@{ Scope; Name; FullName }) } or throws if the entry is not valid
function ConvertFrom-WindowsComponentBackupEntry {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Entry
  )
  $isEntry = ($Entry -is [System.Collections.IDictionary] -or $Entry -is [PSCustomObject]) -and "$(Get-PropertyValue $Entry 'WinEnsBackupEntry')" -eq '3'
  if (-not $isEntry) { throw "La copia de respaldo no tiene el formato esperado para un componente de Windows." }
  $exists = Get-PropertyValue $Entry 'Exists'
  if ($exists -isnot [bool]) { throw "La copia de respaldo no indica si había componentes presentes." }

  $value = Get-PropertyValue $Entry 'Value'
  # Assigned in each branch: assigning the result of an 'if' would unroll a list. Lists are checked before
  # PSCustomObject, because -is [PSCustomObject] is also true for any object wrapped in a PSObject
  if ($null -eq $value) { $rawItems = @() }
  elseif ($value -is [System.Collections.IDictionary]) { $rawItems = @($value) }
  elseif ($value -is [string]) { throw "La copia de respaldo contiene una lista de componentes no válida." }
  elseif ($value -is [System.Collections.IEnumerable]) {
    # Copied element by element: @($value) fails for a generic List[object] held in an [object] variable
    $copy = New-Object System.Collections.Generic.List[object]
    foreach ($element in $value) { $copy.Add($element) }
    $rawItems = $copy.ToArray()
  }
  elseif ($value -is [PSCustomObject]) { $rawItems = @($value) }
  else { throw "La copia de respaldo contiene una lista de componentes no válida." }

  $allScopes = @('Provisioned', 'Installed', 'Capability', 'Feature')
  $items = New-Object System.Collections.Generic.List[object]
  foreach ($raw in $rawItems) {
    if (-not ($raw -is [System.Collections.IDictionary] -or $raw -is [PSCustomObject])) { throw "La copia de respaldo contiene un componente no válido." }
    $scope = Get-PropertyValue $raw 'Scope'
    $name = Get-PropertyValue $raw 'Name'
    $fullName = Get-PropertyValue $raw 'FullName'
    if ($scope -isnot [string] -or $allScopes -cnotcontains $scope) { throw "La copia de respaldo contiene un componente con un ámbito no válido: '$scope'." }
    if ($name -isnot [string] -or -not $name.Trim()) { throw "La copia de respaldo contiene un componente sin nombre." }
    if ($null -ne $fullName -and $fullName -isnot [string]) { throw "La copia de respaldo contiene un componente con un nombre completo no válido." }
    $items.Add([PSCustomObject]@{ Scope = $scope; Name = $name; FullName = $(if ($fullName) { $fullName } else { $name }) })
  }
  if ($exists -and $items.Count -eq 0) { throw "La copia de respaldo indica que había componentes presentes, pero no los contiene." }
  if (-not $exists -and $items.Count -gt 0) { throw "La copia de respaldo indica que no había componentes presentes, pero contiene algunos." }
  return [PSCustomObject]@{ Exists = $exists; Items = $items.ToArray() }
}

# Reason reported when the backup holds items of another kind than the one the policy defines now
function Get-WindowsComponentDefinitionChangedReason {
  return 'La definición de la política ha cambiado desde la copia de respaldo (tipo de componente distinto). Revisa en la copia qué componentes se eliminaron y reinstálalos manualmente si es necesario.'
}

# True if every item of the backup has a scope of the kind that the policy defines now
function Test-WindowsComponentBackupDefinition {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter()]
    [AllowNull()]
    [AllowEmptyCollection()]
    [object[]]$Items
  )
  $scopes = Get-WindowsComponentScope -Kind "$(Get-PropertyValue $PolicyMeta 'Kind')"
  foreach ($item in @($Items)) {
    if ($null -eq $item) { continue }
    if ($scopes -cnotcontains "$($item.Scope)") { return $false }
  }
  return $true
}

# Items of the backup that are not present now (same scope and name, case-insensitive). The name, and not the full
# name, is compared: an app reinstalled from the Microsoft Store usually comes back with another version
function Get-WindowsComponentMissingItem {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter()]
    [AllowNull()]
    [AllowEmptyCollection()]
    [object[]]$Items
  )
  $presentKeys = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
  # Get-PropertyValue returns an array as one object: it is assigned first, then enumerated
  $present = Get-PropertyValue $PolicyMeta 'PresentItems'
  foreach ($item in @($present)) {
    if ($null -ne $item) { $null = $presentKeys.Add("$($item.Scope)|$($item.Name)") }
  }
  $missing = @(foreach ($item in @($Items)) {
      if ($null -eq $item) { continue }
      if (-not $presentKeys.Contains("$($item.Scope)|$($item.Name)")) { $item }
    })
  return , $missing
}

# Manual action of a restore: the tool cannot reinstall what it removed
function Get-WindowsComponentRestoreReason {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter()]
    [AllowNull()]
    [AllowEmptyCollection()]
    [object[]]$Items
  )
  $where = switch ("$(Get-PropertyValue $PolicyMeta 'Kind')") {
    'AppxPackage' { 'reinstálalo desde Microsoft Store' }
    'Capability' { 'reinstálalo desde Configuración > Sistema > Características opcionales de Windows' }
    default { 'actívalo de nuevo desde Características de Windows (Activar o desactivar las características de Windows)' }
  }
  return "No reversible: la herramienta no puede volver a instalar lo que eliminó; $where`: $(Format-WindowsComponentItem -Items $Items)."
}

# Handles the execution of Windows component policies
function Invoke-WindowsComponentPolicy {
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

  $prefix = "[$GroupName] [$($PolicyInfo.Name)]"

  switch ($Action) {
    "Initialize" {
      try {
        $state = Get-WindowsComponentState -PolicyMeta $PolicyMeta
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Exit-WithError "$prefix $_"
        return
      }
      $names = Get-WindowsComponentItemName -Items $state.Removable
      $PolicyMeta.CurrentValue = [string[]]$names
      $PolicyMeta | Add-Member -NotePropertyName RemovableItems -NotePropertyValue ([object[]]$state.Removable) -Force
      $PolicyMeta | Add-Member -NotePropertyName ProtectedItems -NotePropertyValue ([string[]]$state.Protected) -Force
      $PolicyMeta | Add-Member -NotePropertyName PresentItems -NotePropertyValue ([object[]]$state.Present) -Force
      # Complies when nothing that can be removed is present
      $PolicyMeta.IsValid = (@($state.Removable).Count -eq 0)
      $PolicyMeta.Initialized = $true
    }
    "Test" {
      # The names of what is present (an empty list is shown as '(ninguno)')
      $currentNames = [string[]]@($PolicyMeta.CurrentValue | Where-Object { $_ })
      $expectedShown = Get-WindowsComponentReportedExpected -PolicyMeta $PolicyMeta
      Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $expectedShown -CurrentValue $currentNames -ValidValue:$PolicyMeta.IsValid -PolicyMeta $PolicyMeta
      $protectedNames = Get-PropertyValue $PolicyMeta 'ProtectedItems'
      $protectedList = @(@($protectedNames) | Where-Object { $_ })
      if ($protectedList.Count -gt 0) {
        $text = "$prefix Windows no permite eliminar estas aplicaciones, que forman parte del sistema, por lo que no se eliminarán: $($protectedList -join ', ')."
        if ((Get-PropertyValue $script:Info 'Action') -eq 'Set') { Show-Warning -Message $text } else { Show-Info -Message $text }
      }
      # In a simulation, the planned changes are shown with this action and the Set action never runs
      $removable = Get-PropertyValue $PolicyMeta 'RemovableItems'
      $removableList = @(@($removable) | Where-Object { $null -ne $_ })
      if ((Test-WindowsComponentSimulation) -and $removableList.Count -gt 0) {
        Show-Info -Message "$prefix Simulación: se eliminarían $($removableList.Count) componente(s): $(Format-WindowsComponentItem -Items $removableList)."
      }
    }
    "Backup" {
      Show-Info -Message "$prefix Creando copia de respaldo..." -NoConsole
      $Backup[$PolicyInfo.Name] = New-WindowsComponentBackupEntry -PolicyMeta $PolicyMeta
      Save-Backup -GroupName $GroupName -PolicyName $PolicyInfo.Name
    }
    "Set" {
      if ($PolicyMeta.IsValid) {
        Show-Info -Message "$prefix La política ya cumplía con el perfil."
        return
      }
      # Get-PropertyValue returns an array as one object: it is assigned first, then enumerated
      $removable = Get-PropertyValue $PolicyMeta 'RemovableItems'
      $items = @(@($removable) | Where-Object { $null -ne $_ })
      if (Test-WindowsComponentSimulation) {
        Show-Info -Message "$prefix Simulación: se eliminarían $($items.Count) componente(s): $(Format-WindowsComponentItem -Items $items). No se ha eliminado nada."
        return
      }
      $protectedNames = Get-PropertyValue $PolicyMeta 'ProtectedItems'
      $protectedList = @(@($protectedNames) | Where-Object { $_ })
      if ($protectedList.Count -gt 0) {
        # The console already showed it with the planned changes (Test action)
        Show-Warning -Message "$prefix Windows no permite eliminar estas aplicaciones, que forman parte del sistema, por lo que se mantienen: $($protectedList -join ', ')." -NoConsole
      }

      # Several patterns can match the same package: an earlier policy of this execution may have removed some of these
      # items (it clears the cache of what is present), so only what is still present is removed
      try {
        $fresh = Get-WindowsComponentState -PolicyMeta $PolicyMeta
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Exit-WithError "$prefix $_"
        return
      }
      $stillPresent = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
      foreach ($freshItem in @($fresh.Removable)) { $null = $stillPresent.Add("$($freshItem.Scope)|$($freshItem.FullName)") }
      $items = @($items | Where-Object { $stillPresent.Contains("$($_.Scope)|$($_.FullName)") })
      if ($items.Count -eq 0) {
        Show-Success "$prefix Política ajustada correctamente: otra política de esta ejecución ya había eliminado sus componentes."
        return
      }

      Show-Info -Message "$prefix Eliminando $($items.Count) componente(s): $(Format-WindowsComponentItem -Items $items)..."
      # Each item is removed on its own: one that fails does not stop the others
      $failures = New-Object System.Collections.Generic.List[string]
      try {
        foreach ($item in $items) {
          try {
            Remove-WindowsComponentItem -Item $item
            Show-Info -Message "$prefix Eliminado: $(Format-WindowsComponentItem -Items @($item))." -NoConsole
          }
          catch {
            if (Test-WinEnsExit $_) { throw }
            $failures.Add("$(Format-WindowsComponentItem -Items @($item)): $_")
          }
        }
      }
      finally {
        # What is present has changed: the validation reads it again
        Clear-WindowsComponentCache
      }
      if ($failures.Count -gt 0) {
        Exit-WithError "$prefix No se han podido eliminar $($failures.Count) de $($items.Count) componente(s): $($failures -join '; ')"
        return
      }
      Show-Success "$prefix Política ajustada correctamente."
    }
    "Restore" {
      try {
        $entry = ConvertFrom-WindowsComponentBackupEntry -Entry $Backup[$PolicyInfo.Name]
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Exit-WithError "$prefix No se ha podido restaurar la copia de respaldo: $_"
        return
      }
      # Nothing is ever reinstalled: what is missing is reported as a manual action, and the validation does not retry it
      $reason = $null
      if (-not (Test-WindowsComponentBackupDefinition -PolicyMeta $PolicyMeta -Items $entry.Items)) {
        $reason = Get-WindowsComponentDefinitionChangedReason
      }
      else {
        $missingList = Get-WindowsComponentMissingItem -PolicyMeta $PolicyMeta -Items $entry.Items
        $missing = @(@($missingList) | Where-Object { $null -ne $_ })
        if ($missing.Count -gt 0) { $reason = Get-WindowsComponentRestoreReason -PolicyMeta $PolicyMeta -Items $missing }
      }
      if (-not $reason) {
        Show-Info -Message "$prefix La política ya tenía el valor original. No se realizará ninguna acción."
        return
      }
      Show-Warning -Message "$prefix $reason"
      Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason $reason
      $PolicyMeta | Add-Member -NotePropertyName RestorePending -NotePropertyValue $false -Force
      $PolicyMeta | Add-Member -NotePropertyName RestoreUnavailable -NotePropertyValue $true -Force
    }
    "RestorePending" {
      try {
        $entry = ConvertFrom-WindowsComponentBackupEntry -Entry $Backup[$PolicyInfo.Name]
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        # The restore reports the error
        Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $true
        return
      }
      if (-not (Test-WindowsComponentBackupDefinition -PolicyMeta $PolicyMeta -Items $entry.Items)) {
        $reason = Get-WindowsComponentDefinitionChangedReason
        Show-Warning -Message "$prefix $reason"
        Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $true -Unavailable -Reason $reason
        return
      }
      $missingList = Get-WindowsComponentMissingItem -PolicyMeta $PolicyMeta -Items $entry.Items
      $missing = @(@($missingList) | Where-Object { $null -ne $_ })
      if ($missing.Count -eq 0) {
        Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $false
        return
      }
      $reason = Get-WindowsComponentRestoreReason -PolicyMeta $PolicyMeta -Items $missing
      Show-Warning -Message "$prefix $reason"
      Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $true -Unavailable -Reason $reason
    }
    "Assert" {
      # A restore never changes anything (removals cannot be undone), so there is nothing to validate or retry
      if ((Get-PropertyValue $script:Info 'Action') -ne 'Set') { return }
      Invoke-WindowsComponentPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Initialize"
      if (-not $PolicyMeta.IsValid) {
        $script:AnyPolicyNotValidated = $true
        Show-Warning -Message "$prefix La política se encuentra desajustada. Reintentando..."
        Invoke-WindowsComponentPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Set"
      }
    }
    Default {
      Exit-WithError "$prefix Acción '$($Action)' no soportada."
      return
    }
  }
}
