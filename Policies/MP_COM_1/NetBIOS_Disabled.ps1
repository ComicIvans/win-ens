###############################################################################
# NetBIOS_Disabled.ps1
# NetBIOS sobre TCP/IP desactivado en todas las interfaces de red
###############################################################################
# Each network interface has a key HKLM\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces\Tcpip_{GUID}
# whose value NetbiosOptions (DWORD) decides NetBIOS over TCP/IP: 0 = the setting of the DHCP server (the default when
# the value is missing), 1 = enabled, 2 = disabled. Every interface must have 2. Interfaces added later get the
# default value and are reported by the next check. The change takes effect when the adapter restarts (or after a
# restart of the computer).

[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name                 = 'NetBIOS_Disabled'
  Description          = 'NetBIOS sobre TCP/IP desactivado en todas las interfaces de red'
  Type                 = 'Custom'
  EnsMeasure           = 'mp.com.1'
  Reference            = 'Microsoft: SetTcpipNetbios (Win32_NetworkAdapterConfiguration)'
  Source               = 'Extensión'
  RequiresRestart      = $true
  ExpectedValue        = 2
  IsValid              = $null
  CurrentValue         = $null
  Interfaces           = @()   # { Name; Exists; Value } of every interface
  RequiresManualAction = $false
  ManualActionOnly     = $false
  ManualActionReason   = $null
}

# Registry key (under HKLM) that holds one subkey per interface
function Get-NetBiosInterfacesKeyPath {
  return 'SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces'
}

# Names of the interface subkeys (Tcpip_{GUID}). An empty list when NetBT has no interfaces
function Get-NetBiosInterfaceName {
  $names = New-Object System.Collections.Generic.List[string]
  $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey((Get-NetBiosInterfacesKeyPath), $false)
  if ($null -ne $key) {
    try {
      foreach ($name in $key.GetSubKeyNames()) {
        if ($name -like 'Tcpip_*') { $names.Add($name) }
      }
    }
    finally {
      $key.Dispose()
    }
  }
  return , $names.ToArray()
}

# Reads NetbiosOptions of an interface: { KeyExists; Exists; Value }. Value is $null when the value is missing or is
# not a DWORD
function Get-NetBiosOption {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Interface
  )
  $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("$(Get-NetBiosInterfacesKeyPath)\$Interface", $false)
  if ($null -eq $key) { return [PSCustomObject]@{ KeyExists = $false; Exists = $false; Value = $null } }
  try {
    if (@($key.GetValueNames()) -notcontains 'NetbiosOptions') {
      return [PSCustomObject]@{ KeyExists = $true; Exists = $false; Value = $null }
    }
    $value = $null
    if ($key.GetValueKind('NetbiosOptions') -eq [Microsoft.Win32.RegistryValueKind]::DWord) { $value = [int]$key.GetValue('NetbiosOptions') }
    return [PSCustomObject]@{ KeyExists = $true; Exists = $true; Value = $value }
  }
  finally {
    $key.Dispose()
  }
}

# Writes NetbiosOptions (DWORD) of an interface. Throws if the key of the interface does not exist
function Set-NetBiosOption {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Interface,
    [Parameter(Mandatory = $true)]
    [int]$Value
  )
  $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("$(Get-NetBiosInterfacesKeyPath)\$Interface", $true)
  if ($null -eq $key) { throw "No existe la interfaz '$Interface'." }
  try { $key.SetValue('NetbiosOptions', $Value, [Microsoft.Win32.RegistryValueKind]::DWord) } finally { $key.Dispose() }
}

# Removes NetbiosOptions of an interface (it then takes the setting of the DHCP server)
function Remove-NetBiosOption {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Interface
  )
  $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("$(Get-NetBiosInterfacesKeyPath)\$Interface", $true)
  if ($null -eq $key) { return }
  try { $key.DeleteValue('NetbiosOptions', $false) } finally { $key.Dispose() }
}

# Text of a value of NetbiosOptions
function Format-NetBiosOption {
  param(
    [Parameter(Mandatory = $true)]
    [object]$Option
  )
  if (-not $Option.Exists) { return 'sin valor (según DHCP)' }
  switch ("$($Option.Value)") {
    '0' { return 'según DHCP (0)' }
    '1' { return 'activado (1)' }
    '2' { return 'desactivado (2)' }
    '' { return 'valor no válido' }
  }
  return "valor desconocido ($($Option.Value))"
}

# Reads every interface: list of { Name; Exists; Value }
function Get-NetBiosInterfaceState {
  $names = Get-NetBiosInterfaceName
  $list = New-Object System.Collections.Generic.List[object]
  foreach ($name in @($names)) {
    $option = Get-NetBiosOption -Interface $name
    if (-not $option.KeyExists) { continue }
    $list.Add([PSCustomObject]@{ Name = "$name"; Exists = [bool]$option.Exists; Value = $option.Value })
  }
  return , $list.ToArray()
}

# Converts a backup value into a list of { Name; Exists; Value }. Throws if the backup is not valid: the names become
# registry paths, so only names of interfaces (Tcpip_{GUID}) are accepted
function ConvertFrom-NetBiosBackup {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )
  if ("$(Get-PropertyValue $Value 'Format')" -ne 'NetBIOS') { throw "La copia de respaldo no contiene valores válidos para esta política." }
  $entries = New-Object System.Collections.Generic.List[object]
  $interfaces = Get-PropertyValue $Value 'Interfaces'
  # A list of one element may have been read back as the element itself (a dictionary is not enumerated by foreach)
  foreach ($item in $interfaces) {
    if ($null -eq $item) { continue }
    $name = Get-PropertyValue $item 'Name'
    $exists = Get-PropertyValue $item 'Exists'
    $raw = Get-PropertyValue $item 'Value'
    $number = ConvertTo-PolicyNumber $raw
    $validName = $name -is [string] -and $name -match '\ATcpip_\{[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}\}\z'
    # A DWORD is read as a signed Int32 (values from 0x80000000 are negative) and saved like that; an unsigned value
    # (from an older or edited backup) is accepted too
    $validValue = ($exists -eq $false -and $null -eq $raw) -or ($exists -eq $true -and ($null -eq $raw -or ($null -ne $number -and $number -ge [int]::MinValue -and $number -le 0xFFFFFFFFL)))
    if (-not $validName -or $exists -isnot [bool] -or -not $validValue) {
      throw "La copia de respaldo contiene una entrada no válida."
    }
    $intValue = $null
    if ($null -ne $number) {
      if ($number -gt [int]::MaxValue) { $intValue = [int]($number - 0x100000000L) } else { $intValue = [int]$number }
    }
    $entries.Add([PSCustomObject]@{ Name = $name; Exists = $exists; Value = $intValue })
  }
  return , $entries.ToArray()
}

# Returns, for each backup entry, { Entry; Current } (Current.KeyExists is $false when the interface no longer exists)
function Get-NetBiosRestorePair {
  $entries = ConvertFrom-NetBiosBackup $Backup[$PolicyInfo.Name]
  $pairs = New-Object System.Collections.Generic.List[object]
  foreach ($entry in @($entries)) {
    $current = Get-NetBiosOption -Interface $entry.Name
    $pairs.Add([PSCustomObject]@{ Entry = $entry; Current = $current })
  }
  return , $pairs.ToArray()
}

# True if the interface already has the value of the backup
function Test-NetBiosRestored {
  param(
    [Parameter(Mandatory = $true)]
    [object]$Pair
  )
  if (-not $Pair.Entry.Exists) { return (-not $Pair.Current.Exists) }
  return ($Pair.Current.Exists -and $null -ne $Pair.Current.Value -and $Pair.Current.Value -eq $Pair.Entry.Value)
}

function Initialize-Policy {
  $state = Get-NetBiosInterfaceState
  $PolicyMeta.Interfaces = @($state)
  $offending = @($PolicyMeta.Interfaces | Where-Object { -not ($_.Exists -and $_.Value -eq $PolicyMeta.ExpectedValue) })
  $PolicyMeta.IsValid = ($offending.Count -eq 0)
  $PolicyMeta.CurrentValue = if ($PolicyMeta.Interfaces.Count -eq 0) {
    'No hay interfaces de red con NetBIOS sobre TCP/IP'
  }
  elseif ($offending.Count -eq 0) {
    "Desactivado en las $($PolicyMeta.Interfaces.Count) interfaces"
  }
  else {
    "Sin desactivar en $($offending.Count) de $($PolicyMeta.Interfaces.Count) interfaces: " + (($offending | ForEach-Object { "$($_.Name) = $(Format-NetBiosOption $_)" }) -join '; ')
  }
  $PolicyMeta.RequiresManualAction = $false
  $PolicyMeta.ManualActionOnly = $false
  $PolicyMeta.ManualActionReason = $null
}

function Test-Policy {
  Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue 'NetbiosOptions = 2 en todas las interfaces' -CurrentValue $PolicyMeta.CurrentValue -ValidValue:$PolicyMeta.IsValid -PolicyMeta $PolicyMeta
}

function Backup-Policy {
  # Every interface, read again: Restore puts back each saved interface that still exists. The same content serves as
  # the copy taken before a restore
  $state = Get-NetBiosInterfaceState
  $Backup[$PolicyInfo.Name] = [PSCustomObject]@{
    Format     = 'NetBIOS'
    Interfaces = @($state | ForEach-Object { [PSCustomObject]@{ Name = $_.Name; Exists = $_.Exists; Value = $_.Value } })
  }
  Save-Backup -GroupName $GroupName -PolicyName $PolicyInfo.Name
}

function Set-Policy {
  # Read the interfaces again: one may have been added since the plan
  Initialize-Policy
  foreach ($interface in @($PolicyMeta.Interfaces)) {
    if ($interface.Exists -and $interface.Value -eq $PolicyMeta.ExpectedValue) { continue }
    Set-NetBiosOption -Interface $interface.Name -Value ([int]$PolicyMeta.ExpectedValue)
  }
}

function Restore-Policy {
  $pairs = Get-NetBiosRestorePair
  $missing = New-Object System.Collections.Generic.List[string]
  $unknown = New-Object System.Collections.Generic.List[string]
  foreach ($pair in @($pairs)) {
    if (-not $pair.Current.KeyExists) { $missing.Add($pair.Entry.Name); continue }
    if (Test-NetBiosRestored -Pair $pair) { continue }
    if (-not $pair.Entry.Exists) {
      Remove-NetBiosOption -Interface $pair.Entry.Name
    }
    elseif ($null -eq $pair.Entry.Value) {
      # The original value was not a DWORD: it cannot be written back as it was
      $unknown.Add($pair.Entry.Name)
    }
    else {
      Set-NetBiosOption -Interface $pair.Entry.Name -Value $pair.Entry.Value
    }
  }
  if ($missing.Count -gt 0) {
    Show-Warning "[$($PolicyInfo.Name)] Las interfaces $($missing -join ', ') ya no existen, por lo que no se restaurarán."
  }
  if ($unknown.Count -gt 0) {
    Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason "El valor original de NetbiosOptions de $($unknown -join ', ') no era un DWORD y no se puede restaurar: revísalo en HKLM\$(Get-NetBiosInterfacesKeyPath)."
  }
}

function Assert-Policy {
  switch ($script:Info.Action) {
    "Set" {
      Initialize-Policy
      return [bool]$PolicyMeta.IsValid
    }
    "Restore" {
      # Only the saved interfaces that still exist are compared. A value that was not a DWORD cannot be restored
      $unrestorable = New-Object System.Collections.Generic.List[string]
      # Assigned first: the function returns its list as one object, and @() around the call would wrap it again
      $restorePairs = Get-NetBiosRestorePair
      foreach ($pair in @($restorePairs)) {
        if (-not $pair.Current.KeyExists -or (Test-NetBiosRestored -Pair $pair)) { continue }
        if ($pair.Entry.Exists -and $null -eq $pair.Entry.Value) { $unrestorable.Add($pair.Entry.Name); continue }
        return $false
      }
      if ($unrestorable.Count -gt 0) {
        $PolicyMeta | Add-Member -NotePropertyName RestoreUnavailable -NotePropertyValue $true -Force
        $PolicyMeta | Add-Member -NotePropertyName RestoreUnavailableReason -NotePropertyValue "El valor original de NetbiosOptions de $($unrestorable -join ', ') no era un DWORD y no se puede restaurar." -Force
        return $false
      }
      return $true
    }
  }
  return $true
}
