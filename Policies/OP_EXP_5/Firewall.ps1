###############################################################################
# Firewall.ps1
# Firewall
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name        = 'Firewall'
  Description = 'Firewall'
  Type        = 'Custom'
  EnsMeasure  = 'mp.com.1'
  IsValid     = $null
  Windows     = $null
  OtherFw     = $null
  AccessRisk  = $null   # 'RemoteDesktop' when enabling Windows Firewall would block the inbound Remote Desktop connections
}

# True if enabled inbound rules of the "Remote Desktop" group allow the connections in every given firewall profile.
# The shadowing rule does not open the Remote Desktop port, so it is not counted. A query without results reports an
# error, so the rules of the group are read and filtered here; if they cannot be read, it returns $false
function Test-FirewallRemoteDesktopAllowed {
  param(
    [Parameter()]
    [string[]]$Profiles = @('Domain', 'Private', 'Public')
  )
  $rules = @(Get-NetFirewallRule -Group '@FirewallAPI.dll,-28752' -ErrorAction SilentlyContinue | Where-Object {
      "$($_.Direction)" -eq 'Inbound' -and "$($_.Enabled)" -eq 'True' -and "$($_.Action)" -eq 'Allow' -and "$($_.Name)" -ne 'RemoteDesktop-Shadow-In-TCP'
    })
  if ($rules.Count -eq 0) { return $false }
  $bits = @{ Domain = 1; Private = 2; Public = 4 }
  foreach ($name in $Profiles) {
    # Profile 0 means "any profile"
    $covering = @($rules | Where-Object { $p = [int]$_.Profile; $p -eq 0 -or ($p -band $bits[$name]) })
    if ($covering.Count -eq 0) { return $false }
  }
  return $true
}

# Reads the state of the Windows Firewall profiles. Throws if it cannot be read
function Get-FirewallProfileState {
  $state = [ordered]@{}
  foreach ($p in @(Get-NetFirewallProfile -ErrorAction Stop)) { $state["$($p.Name)"] = [bool]$p.Enabled }
  foreach ($name in @('Domain', 'Private', 'Public')) {
    if (-not $state.Contains($name)) { throw "No se ha podido leer el perfil '$name' del Firewall de Windows." }
  }
  return $state
}

function Initialize-Policy {
  # Third-party firewalls registered in the Security Center. Bit 0x1000 of productState means "enabled"
  $products = @()
  try {
    $products = @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName FirewallProduct -ErrorAction Stop)
  }
  catch {
    Show-Warning "[$($PolicyInfo.Name)] No se han podido consultar los firewalls registrados en el Centro de seguridad: $_" -NoConsole
  }
  $PolicyMeta.OtherFw = @(
    $products | Where-Object { $null -ne $_ } | ForEach-Object {
      [PSCustomObject]@{
        Name         = "$($_.displayName)"
        ProductState = $_.productState
        Enabled      = [bool]([int64]$_.productState -band 0x1000)
      }
    }
  )

  $PolicyMeta.Windows = Get-FirewallProfileState

  # Valid if an enabled third-party firewall is registered or all Windows Firewall profiles are enabled
  $windowsAllOn = $PolicyMeta.Windows.Domain -and $PolicyMeta.Windows.Private -and $PolicyMeta.Windows.Public
  $otherEnabled = @($PolicyMeta.OtherFw | Where-Object { $_.Enabled }).Count -gt 0
  $PolicyMeta.IsValid = [bool]($windowsAllOn -or $otherEnabled)

  # Enabling the firewall without a rule that allows Remote Desktop would block the next remote connections. The
  # engine only takes this into account when the tool runs in a Remote Desktop session
  # This depends on the state of Windows Firewall, not on whether the policy complies: restoring a copy taken before a
  # restore can enable Windows Firewall even when a third-party firewall makes the policy comply now
  $PolicyMeta.AccessRisk = $null
  if (-not $windowsAllOn) {
    $off = @('Domain', 'Private', 'Public' | Where-Object { -not $PolicyMeta.Windows[$_] })
    if (-not (Test-FirewallRemoteDesktopAllowed -Profiles $off)) { $PolicyMeta.AccessRisk = 'RemoteDesktop' }
  }
}

function Test-Policy {
  $expected = 'Windows Firewall (Domain=On, Private=On, Public=On)'
  $current = @()

  foreach ($fw in @($PolicyMeta.OtherFw | Where-Object { $null -ne $_ })) {
    $state = if ($fw.Enabled) { 'On' } else { 'Off' }
    $current += "$($fw.Name) ($state)"
  }

  $d = if ($PolicyMeta.Windows.Domain) { 'On' } else { 'Off' }
  $p = if ($PolicyMeta.Windows.Private) { 'On' } else { 'Off' }
  $u = if ($PolicyMeta.Windows.Public) { 'On' } else { 'Off' }
  $current += "Windows Firewall (Domain=$d, Private=$p, Public=$u)"

  Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $expected -CurrentValue ($current -join ', ') -ValidValue:$PolicyMeta.IsValid
}

function Backup-Policy {
  $Backup[$PolicyInfo.Name] = [PSCustomObject]@{
    Windows = [PSCustomObject]@{
      Domain  = [bool]$PolicyMeta.Windows.Domain
      Private = [bool]$PolicyMeta.Windows.Private
      Public  = [bool]$PolicyMeta.Windows.Public
    }
    OtherFw = $PolicyMeta.OtherFw
    # A copy taken when applying the profile while a third-party firewall protected the computer must not change
    # Windows Firewall when restored (the profile did not change it). Copies taken before a restore always restore it
    SkipRestore = [bool]($Global:Info.Action -eq 'Set' -and @($PolicyMeta.OtherFw | Where-Object { $_.Enabled }).Count -gt 0)
  }
  Save-Backup
}

# Returns the Windows Firewall profile states saved in the backup. Throws if they are not valid
function Get-FirewallBackupState {
  $snap = $Backup[$PolicyInfo.Name]
  if ($null -eq $snap -or $null -eq $snap.Windows) { throw "La copia de respaldo no contiene el estado del Firewall de Windows." }
  $state = [ordered]@{}
  foreach ($name in @('Domain', 'Private', 'Public')) {
    $value = $snap.Windows.$name
    if ($value -isnot [bool]) { throw "La copia de respaldo contiene un valor no válido para el perfil '$name'." }
    $state[$name] = $value
  }
  return $state
}

function Set-Policy {
  # A registered but disabled third-party firewall does not protect the computer, so Windows Firewall is enabled
  Set-NetFirewallProfile -Profile Domain, Private, Public -Enabled True -ErrorAction Stop
}

# True if the backup was taken while a third-party firewall protected the computer. The policy already complied then,
# so applying the profile did not change Windows Firewall and there is nothing to restore. Backups taken before the
# Enabled field existed did not change Windows Firewall when any third-party firewall was registered
function Test-FirewallBackupHadOtherFirewall {
  $snap = $Backup[$PolicyInfo.Name]
  # Current backups record the decision; the rule below only applies to backups taken before SkipRestore existed
  $hasSkip = if ($snap -is [System.Collections.IDictionary]) { $snap.Contains('SkipRestore') } else { $null -ne $snap.PSObject.Properties['SkipRestore'] }
  if ($hasSkip) { return ($snap.SkipRestore -eq $true) }
  foreach ($fw in @($snap.OtherFw | Where-Object { $null -ne $_ })) {
    # Backups are loaded as dictionaries; backups taken in the same execution hold objects
    $hasEnabled = if ($fw -is [System.Collections.IDictionary]) { $fw.Contains('Enabled') } else { $null -ne $fw.PSObject.Properties['Enabled'] }
    if (-not $hasEnabled -or $fw.Enabled -eq $true) { return $true }
  }
  return $false
}

function Restore-Policy {
  if (Test-FirewallBackupHadOtherFirewall) {
    Show-Warning "[$($PolicyInfo.Name)] La copia se tomó con un firewall de terceros activo, por lo que no se cambió el Firewall de Windows y no hay nada que restaurar."
    return
  }
  $state = Get-FirewallBackupState
  foreach ($name in $state.Keys) {
    Set-NetFirewallProfile -Profile $name -Enabled $(if ($state[$name]) { 'True' } else { 'False' }) -ErrorAction Stop
  }
}

function Assert-Policy {
  switch ($Global:Info.Action) {
    "Set" {
      Initialize-Policy
      return [bool]$PolicyMeta.IsValid
    }
    "Restore" {
      if (Test-FirewallBackupHadOtherFirewall) { return $true }
      $expected = Get-FirewallBackupState
      $current = Get-FirewallProfileState
      foreach ($name in $expected.Keys) {
        if ($current[$name] -ne $expected[$name]) { return $false }
      }
      return $true
    }
  }
  return $true
}
