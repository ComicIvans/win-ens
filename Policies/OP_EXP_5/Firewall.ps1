###############################################################################
# Firewall.ps1
# Firewall
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name                   = 'Firewall'
  Description            = 'Firewall'
  Type                   = 'Custom'
  EnsMeasure             = 'mp.com.1'
  # Values of the registry.pol of the CCN template for the three profiles: DefaultInboundAction=1 (block),
  # DefaultOutboundAction=0 (allow), LogDroppedPackets=1 and LogFileSize=4096
  ExpectedInboundAction  = 'Block'
  ExpectedOutboundAction = 'Allow'
  # Blocking outbound connections is stricter than the template: a computer that already blocks them is not weakened
  AcceptedOutboundActions = @('Allow', 'Block')
  RequireLogBlocked      = $true
  MinLogMaxSizeKilobytes = 4096
  IsValid                = $null
  Windows                = $null   # Profile -> $true if Windows Firewall is enabled (effective state, ActiveStore)
  Profiles               = $null   # Profile -> effective settings (ActiveStore)
  Persistent             = $null   # Profile -> settings of the local store (PersistentStore), used by Backup and Restore
  Issues                 = $null   # Profile -> settings that do not comply (effective state)
  GroupPolicyIssues      = $null   # 'Profile: setting' that do not comply because a group policy enforces them
  OtherFw                = $null
  AccessRisk             = $null   # 'RemoteDesktop' when applying the policy would block the inbound Remote Desktop connections
  RequiresManualAction   = $false
  ManualActionOnly       = $false
  ManualActionReason     = $null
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
      "$($_.Direction)" -eq 'Inbound' -and "$($_.Enabled)" -eq 'True' -and "$($_.Action)" -eq 'Allow' -and "$(Get-PropertyValue $_ 'Name')" -ne 'RemoteDesktop-Shadow-In-TCP'
    })
  if ($rules.Count -eq 0) { return $false }
  $bits = @{ Domain = 1; Private = 2; Public = 4 }
  foreach ($name in $Profiles) {
    # Profile 0 (or no profile) means "any profile"
    $covering = @($rules | Where-Object { $p = [int](Get-PropertyValue $_ 'Profile'); $p -eq 0 -or ($p -band $bits[$name]) })
    if ($covering.Count -eq 0) { return $false }
  }
  return $true
}

# Reads the Windows Firewall profiles of a store: ActiveStore is the effective state (local settings combined with the
# group policies), PersistentStore the local settings that Set-NetFirewallProfile writes. Returns Profile -> settings
# as text ($null when a value is missing): Enabled, DefaultInboundAction, DefaultOutboundAction, LogBlocked
# (True/False/NotConfigured, Allow/Block/NotConfigured) and LogMaxSizeKilobytes (number). Throws if it cannot be read
function Get-FirewallProfileState {
  param(
    [Parameter()]
    [ValidateSet('ActiveStore', 'PersistentStore')]
    [string]$PolicyStore = 'ActiveStore'
  )
  $state = [ordered]@{}
  foreach ($p in @(Get-NetFirewallProfile -PolicyStore $PolicyStore -ErrorAction Stop)) {
    $settings = [ordered]@{}
    foreach ($name in @('Enabled', 'DefaultInboundAction', 'DefaultOutboundAction', 'LogBlocked')) {
      $value = Get-PropertyValue $p $name
      $settings[$name] = if ($null -eq $value -or "$value" -eq '') { $null } else { "$value" }
    }
    $settings['LogMaxSizeKilobytes'] = ConvertTo-PolicyNumber (Get-PropertyValue $p 'LogMaxSizeKilobytes')
    $state["$($p.Name)"] = $settings
  }
  foreach ($name in @('Domain', 'Private', 'Public')) {
    if (-not $state.Contains($name)) { throw "No se ha podido leer el perfil '$name' del Firewall de Windows." }
  }
  return $state
}

# Converts the settings of a profile (Get-FirewallProfileState) into their effective meaning. NotConfigured takes the
# default of Windows: firewall enabled, inbound connections blocked, outbound allowed and dropped packets not logged
function ConvertTo-FirewallEffectiveSetting {
  param(
    [Parameter(Mandatory = $true)]
    [System.Collections.IDictionary]$Settings
  )
  return [PSCustomObject]@{
    Enabled               = ("$($Settings['Enabled'])" -in @('True', 'NotConfigured'))
    DefaultInboundAction  = $(if ("$($Settings['DefaultInboundAction'])" -eq 'Allow') { 'Allow' } else { 'Block' })
    DefaultOutboundAction = $(if ("$($Settings['DefaultOutboundAction'])" -eq 'Block') { 'Block' } else { 'Allow' })
    LogBlocked            = ("$($Settings['LogBlocked'])" -eq 'True')
    LogMaxSizeKilobytes   = $Settings['LogMaxSizeKilobytes']
  }
}

# Returns the names of the settings of a profile (effective meaning) that do not comply with the policy
function Get-FirewallSettingIssue {
  param(
    [Parameter(Mandatory = $true)]
    [object]$Effective
  )
  $issues = New-Object System.Collections.Generic.List[string]
  if (-not $Effective.Enabled) { $issues.Add('Enabled') }
  if ($Effective.DefaultInboundAction -ne $PolicyMeta.ExpectedInboundAction) { $issues.Add('DefaultInboundAction') }
  if (@($PolicyMeta.AcceptedOutboundActions) -notcontains $Effective.DefaultOutboundAction) { $issues.Add('DefaultOutboundAction') }
  if ($PolicyMeta.RequireLogBlocked -and -not $Effective.LogBlocked) { $issues.Add('LogBlocked') }
  if ($null -eq $Effective.LogMaxSizeKilobytes -or $Effective.LogMaxSizeKilobytes -lt $PolicyMeta.MinLogMaxSizeKilobytes) { $issues.Add('LogMaxSizeKilobytes') }
  return $issues.ToArray()
}

# Returns Profile -> values defined by a group policy (local or of the domain) under
# HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\<Profile>Profile (and its Logging subkey): EnableFirewall,
# DefaultInboundAction, DefaultOutboundAction, LogDroppedPackets and LogFileSize. Those values prevail over the local
# settings, so Set-NetFirewallProfile cannot change them
function Get-FirewallGroupPolicyValue {
  $result = @{}
  foreach ($name in @('Domain', 'Private', 'Public')) {
    $values = @{}
    $key = "HKLM:\SOFTWARE\Policies\Microsoft\WindowsFirewall\$($name)Profile"
    foreach ($path in @($key, "$key\Logging")) {
      if (-not (Test-Path -LiteralPath $path)) { continue }
      $item = Get-ItemProperty -LiteralPath $path -ErrorAction Stop
      foreach ($valueName in @('EnableFirewall', 'DefaultInboundAction', 'DefaultOutboundAction', 'LogDroppedPackets', 'LogFileSize')) {
        $value = Get-PropertyValue $item $valueName
        if ($null -ne $value) { $values[$valueName] = $value }
      }
    }
    $result[$name] = $values
  }
  return $result
}

# Returns the settings of a profile that a group policy sets to a value that does not comply
function Get-FirewallGroupPolicyIssue {
  param(
    [Parameter()]
    [AllowNull()]
    [System.Collections.IDictionary]$Values
  )
  $issues = New-Object System.Collections.Generic.List[string]
  if ($null -eq $Values) { return $issues.ToArray() }
  $number = { param($Name) ConvertTo-PolicyNumber $Values[$Name] }
  if ((& $number 'EnableFirewall') -eq 0) { $issues.Add('Enabled') }
  # 0 = allow, 1 = block
  $inbound = & $number 'DefaultInboundAction'
  if ($null -ne $inbound -and (@('Allow', 'Block')[[int]($inbound -ne 0)]) -ne $PolicyMeta.ExpectedInboundAction) { $issues.Add('DefaultInboundAction') }
  $outbound = & $number 'DefaultOutboundAction'
  if ($null -ne $outbound -and @($PolicyMeta.AcceptedOutboundActions) -notcontains (@('Allow', 'Block')[[int]($outbound -ne 0)])) { $issues.Add('DefaultOutboundAction') }
  if ($PolicyMeta.RequireLogBlocked -and (& $number 'LogDroppedPackets') -eq 0) { $issues.Add('LogBlocked') }
  $size = & $number 'LogFileSize'
  if ($null -ne $size -and $size -lt $PolicyMeta.MinLogMaxSizeKilobytes) { $issues.Add('LogMaxSizeKilobytes') }
  return $issues.ToArray()
}

# Spanish names of the settings, for the messages
function Get-FirewallSettingLabel {
  param([Parameter(Mandatory = $true)][string]$Setting)
  switch ($Setting) {
    'Enabled' { return 'activado' }
    'DefaultInboundAction' { return 'bloquear conexiones entrantes' }
    'DefaultOutboundAction' { return 'conexiones salientes' }
    'LogBlocked' { return 'registrar paquetes descartados' }
    'LogMaxSizeKilobytes' { return "tamaño del registro >= $($PolicyMeta.MinLogMaxSizeKilobytes) KB" }
  }
  return $Setting
}

function Initialize-Policy {
  # Third-party firewalls registered in the Security Center. Bit 0x1000 of productState means "enabled"
  # (undocumented by Microsoft, but used by every known inventory tool)
  $products = @()
  try {
    $products = @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName FirewallProduct -ErrorAction Stop)
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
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

  # The effective state decides whether the policy complies; the local store is what Set and Restore change
  $active = Get-FirewallProfileState -PolicyStore ActiveStore
  $PolicyMeta.Persistent = Get-FirewallProfileState -PolicyStore PersistentStore
  $groupPolicy = @{}
  try {
    $groupPolicy = Get-FirewallGroupPolicyValue
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Show-Warning "[$($PolicyInfo.Name)] No se han podido leer las directivas de grupo del Firewall de Windows: $_" -NoConsole
  }

  $PolicyMeta.Profiles = [ordered]@{}
  $PolicyMeta.Windows = [ordered]@{}
  $PolicyMeta.Issues = [ordered]@{}
  $gpoIssues = New-Object System.Collections.Generic.List[string]
  $fixable = 0
  foreach ($name in @('Domain', 'Private', 'Public')) {
    $effective = ConvertTo-FirewallEffectiveSetting -Settings $active[$name]
    $PolicyMeta.Profiles[$name] = $effective
    $PolicyMeta.Windows[$name] = [bool]$effective.Enabled
    $issues = @(Get-FirewallSettingIssue -Effective $effective)
    $PolicyMeta.Issues[$name] = $issues
    if ($issues.Count -eq 0) { continue }
    # A setting is enforced by a group policy when the policy key sets it, or when the local value complies but the
    # effective one does not (for example, after Set)
    $persistentIssues = @(Get-FirewallSettingIssue -Effective (ConvertTo-FirewallEffectiveSetting -Settings $PolicyMeta.Persistent[$name]))
    $policyIssues = @(Get-FirewallGroupPolicyIssue -Values $groupPolicy[$name])
    foreach ($issue in $issues) {
      if ($policyIssues -contains $issue -or $persistentIssues -notcontains $issue) { $gpoIssues.Add("${name}: $(Get-FirewallSettingLabel $issue)") }
      else { $fixable++ }
    }
  }
  $PolicyMeta.GroupPolicyIssues = $gpoIssues.ToArray()

  # Valid if an enabled third-party firewall is registered or every profile of Windows Firewall complies
  $windowsCompliant = @($PolicyMeta.Issues.Values | ForEach-Object { @($_) } | Where-Object { $_ }).Count -eq 0
  $otherEnabled = @($PolicyMeta.OtherFw | Where-Object { $_.Enabled }).Count -gt 0
  $PolicyMeta.IsValid = [bool]($windowsCompliant -or $otherEnabled)

  # Settings enforced by a group policy cannot be changed by the tool: they are reported as a manual action
  $PolicyMeta.RequiresManualAction = (-not $PolicyMeta.IsValid -and $gpoIssues.Count -gt 0)
  $PolicyMeta.ManualActionOnly = ($PolicyMeta.RequiresManualAction -and $fixable -eq 0)
  $PolicyMeta.ManualActionReason = if ($PolicyMeta.RequiresManualAction) {
    "Una directiva de grupo (local o del dominio) fija estos valores del Firewall de Windows: $($gpoIssues -join '; '). Corrígela en gpedit.msc (Configuración del equipo > Configuración de Windows > Configuración de seguridad > Firewall de Windows Defender con seguridad avanzada) o en la directiva del dominio."
  }
  else { $null }

  # Enabling the firewall, or blocking inbound connections, without a rule that allows Remote Desktop would block the
  # next remote connections. The engine only takes this into account when the tool runs in a Remote Desktop session.
  # This depends on the state of Windows Firewall, not on whether the policy complies: restoring a copy taken before a
  # restore can enable Windows Firewall even when a third-party firewall makes the policy comply now
  $PolicyMeta.AccessRisk = $null
  $opening = @('Domain', 'Private', 'Public' | Where-Object {
      $p = $PolicyMeta.Profiles[$_]
      -not $p.Enabled -or ($p.DefaultInboundAction -eq 'Allow' -and $PolicyMeta.ExpectedInboundAction -eq 'Block')
    })
  if ($opening.Count -gt 0 -and -not (Test-FirewallRemoteDesktopAllowed -Profiles $opening)) { $PolicyMeta.AccessRisk = 'RemoteDesktop' }
}

# Text of the settings of one profile, for the results table
function Format-FirewallProfile {
  param([Parameter(Mandatory = $true)][string]$Name)
  $p = $PolicyMeta.Profiles[$Name]
  $state = if ($p.Enabled) { 'On' } else { 'Off' }
  $log = if ($p.LogBlocked) { 'Sí' } else { 'No' }
  $size = if ($null -ne $p.LogMaxSizeKilobytes) { "$($p.LogMaxSizeKilobytes) KB" } else { '?' }
  return "$Name=$state (entrada=$($p.DefaultInboundAction), salida=$($p.DefaultOutboundAction), registro descartados=$log, $size)"
}

function Test-Policy {
  $log = if ($PolicyMeta.RequireLogBlocked) { 'registro descartados=Sí, ' } else { '' }
  $expected = "Windows Firewall: Domain, Private y Public=On (entrada=$($PolicyMeta.ExpectedInboundAction), salida=$($PolicyMeta.ExpectedOutboundAction), $($log)tamaño registro>=$($PolicyMeta.MinLogMaxSizeKilobytes) KB)"
  $current = @()

  foreach ($fw in @($PolicyMeta.OtherFw | Where-Object { $null -ne $_ })) {
    $state = if ($fw.Enabled) { 'On' } else { 'Off' }
    $current += "$($fw.Name) ($state)"
  }

  $windows = "Windows Firewall: " + ((@('Domain', 'Private', 'Public') | ForEach-Object { Format-FirewallProfile -Name $_ }) -join '; ')
  if (@($PolicyMeta.OtherFw | Where-Object { $_.Enabled }).Count -gt 0) {
    # The third-party firewall protects the computer: the settings of Windows Firewall are not claimed to comply
    $windows = "configuración del Firewall de Windows no verificable con un firewall de terceros activo ($windows)"
  }
  $current += $windows

  Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $expected -CurrentValue ($current -join ', ') -ValidValue:$PolicyMeta.IsValid -PolicyMeta $PolicyMeta
}

function Backup-Policy {
  # The local store is saved: it is what Set changes and what Restore writes back
  $windows = [ordered]@{}
  $settings = [ordered]@{}
  foreach ($name in @('Domain', 'Private', 'Public')) {
    $local = $PolicyMeta.Persistent[$name]
    $windows[$name] = [bool](ConvertTo-FirewallEffectiveSetting -Settings $local).Enabled
    $settings[$name] = [PSCustomObject]@{
      Enabled               = $local['Enabled']
      DefaultInboundAction  = $local['DefaultInboundAction']
      DefaultOutboundAction = $local['DefaultOutboundAction']
      LogBlocked            = $local['LogBlocked']
      LogMaxSizeKilobytes   = $local['LogMaxSizeKilobytes']
    }
  }
  $Backup[$PolicyInfo.Name] = [PSCustomObject]@{
    # Kept for the readers of the previous format (enabled state of each profile)
    Windows     = [PSCustomObject]$windows
    Settings    = [PSCustomObject]$settings
    OtherFw     = $PolicyMeta.OtherFw
    # A copy taken when applying the profile while a third-party firewall protected the computer must not change
    # Windows Firewall when restored (the profile did not change it). Copies taken before a restore always restore it
    SkipRestore = [bool]($script:Info.Action -eq 'Set' -and @($PolicyMeta.OtherFw | Where-Object { $_.Enabled }).Count -gt 0)
  }
  Save-Backup -GroupName $GroupName -PolicyName $PolicyInfo.Name
}

# Returns the Windows Firewall profile states saved in the backup. Throws if they are not valid
function Get-FirewallBackupState {
  # Backups are loaded as dictionaries; backups taken in the same execution hold objects. The backup file could have
  # been modified, so missing members are read as $null and reported as not valid
  $snap = $Backup[$PolicyInfo.Name]
  $windows = Get-PropertyValue $snap 'Windows'
  if ($null -eq $windows) { throw "La copia de respaldo no contiene el estado del Firewall de Windows." }
  $state = [ordered]@{}
  foreach ($name in @('Domain', 'Private', 'Public')) {
    $value = Get-PropertyValue $windows $name
    if ($value -isnot [bool]) { throw "La copia de respaldo contiene un valor no válido para el perfil '$name'." }
    $state[$name] = $value
  }
  return $state
}

# Returns Profile -> settings saved in the backup (only the values it holds), or $null for backups of the previous
# format, which only hold the enabled state. Throws if a value is not valid: the backup file could have been modified
function Get-FirewallBackupSetting {
  $snap = $Backup[$PolicyInfo.Name]
  $saved = Get-PropertyValue $snap 'Settings'
  if ($null -eq $saved) { return $null }
  $allowed = @{
    Enabled               = @('True', 'False', 'NotConfigured')
    DefaultInboundAction  = @('Allow', 'Block', 'NotConfigured')
    DefaultOutboundAction = @('Allow', 'Block', 'NotConfigured')
    LogBlocked            = @('True', 'False', 'NotConfigured')
  }
  $result = [ordered]@{}
  foreach ($name in @('Domain', 'Private', 'Public')) {
    $profileSettings = Get-PropertyValue $saved $name
    if ($null -eq $profileSettings) { throw "La copia de respaldo no contiene la configuración del perfil '$name'." }
    $values = [ordered]@{}
    foreach ($setting in @($allowed.Keys)) {
      $value = Get-PropertyValue $profileSettings $setting
      if ($null -eq $value) { continue }
      if ($value -isnot [string] -or $allowed[$setting] -notcontains $value) {
        throw "La copia de respaldo contiene un valor no válido para '$setting' del perfil '$name'."
      }
      # The text of the list, with its exact case
      $values[$setting] = @($allowed[$setting] | Where-Object { $_ -eq $value })[0]
    }
    $size = Get-PropertyValue $profileSettings 'LogMaxSizeKilobytes'
    if ($null -ne $size) {
      $number = ConvertTo-PolicyNumber $size
      if ($null -eq $number -or $number -lt 1 -or $number -gt 32767) {
        throw "La copia de respaldo contiene un tamaño de registro no válido para el perfil '$name'."
      }
      $values['LogMaxSizeKilobytes'] = $number
    }
    $result[$name] = $values
  }
  return $result
}

function Set-Policy {
  # A registered but disabled third-party firewall does not protect the computer, so Windows Firewall is configured.
  # Only the profiles that do not comply are changed; the log size is never reduced
  foreach ($name in @('Domain', 'Private', 'Public')) {
    $issues = @($PolicyMeta.Issues[$name])
    if ($issues.Count -eq 0) { continue }
    $params = @{ Name = $name; PolicyStore = 'PersistentStore'; Enabled = 'True'; ErrorAction = 'Stop' }
    if ($issues -contains 'DefaultInboundAction') { $params.DefaultInboundAction = $PolicyMeta.ExpectedInboundAction }
    if ($issues -contains 'DefaultOutboundAction') { $params.DefaultOutboundAction = $PolicyMeta.ExpectedOutboundAction }
    if ($issues -contains 'LogBlocked') { $params.LogBlocked = 'True' }
    if ($issues -contains 'LogMaxSizeKilobytes') {
      $localSize = $PolicyMeta.Persistent[$name]['LogMaxSizeKilobytes']
      if ($null -eq $localSize -or $localSize -lt $PolicyMeta.MinLogMaxSizeKilobytes) { $params.LogMaxSizeKilobytes = $PolicyMeta.MinLogMaxSizeKilobytes }
    }
    Set-NetFirewallProfile @params
  }
}

# True if the backup was taken while a third-party firewall protected the computer. The policy already complied then,
# so applying the profile did not change Windows Firewall and there is nothing to restore. Backups taken before the
# Enabled field existed did not change Windows Firewall when any third-party firewall was registered
function Test-FirewallBackupHadOtherFirewall {
  $snap = $Backup[$PolicyInfo.Name]
  # Current backups record the decision; the rule below only applies to backups taken before SkipRestore existed
  # Backups are loaded as dictionaries; backups taken in the same execution hold objects (Test-HasProperty and
  # Get-PropertyValue read both)
  if (Test-HasProperty $snap 'SkipRestore') { return ((Get-PropertyValue $snap 'SkipRestore') -eq $true) }
  $otherFw = Get-PropertyValue $snap 'OtherFw'
  foreach ($fw in @($otherFw | Where-Object { $null -ne $_ })) {
    if (-not (Test-HasProperty $fw 'Enabled') -or (Get-PropertyValue $fw 'Enabled') -eq $true) { return $true }
  }
  return $false
}

function Restore-Policy {
  if (Test-FirewallBackupHadOtherFirewall) {
    Show-Warning "[$($PolicyInfo.Name)] La copia se tomó con un firewall de terceros activo, por lo que no se cambió el Firewall de Windows y no hay nada que restaurar."
    return
  }
  # Both are validated before anything is changed
  $state = Get-FirewallBackupState
  $saved = Get-FirewallBackupSetting
  foreach ($name in $state.Keys) {
    $params = @{ Name = $name; PolicyStore = 'PersistentStore'; ErrorAction = 'Stop' }
    $params.Enabled = if ($null -ne $saved -and $saved[$name].Contains('Enabled')) { $saved[$name]['Enabled'] } elseif ($state[$name]) { 'True' } else { 'False' }
    if ($null -ne $saved) {
      foreach ($setting in @('DefaultInboundAction', 'DefaultOutboundAction', 'LogBlocked', 'LogMaxSizeKilobytes')) {
        if ($saved[$name].Contains($setting)) { $params[$setting] = $saved[$name][$setting] }
      }
    }
    Set-NetFirewallProfile @params
  }
}

function Assert-Policy {
  switch ($script:Info.Action) {
    "Set" {
      Initialize-Policy
      return [bool]$PolicyMeta.IsValid
    }
    "Restore" {
      if (Test-FirewallBackupHadOtherFirewall) { return $true }
      $expected = Get-FirewallBackupState
      $saved = Get-FirewallBackupSetting
      $current = Get-FirewallProfileState -PolicyStore PersistentStore
      foreach ($name in $expected.Keys) {
        if ($null -ne $saved -and $saved[$name].Contains('Enabled')) {
          if ("$($current[$name]['Enabled'])" -ne $saved[$name]['Enabled']) { return $false }
        }
        elseif ((ConvertTo-FirewallEffectiveSetting -Settings $current[$name]).Enabled -ne $expected[$name]) { return $false }
        if ($null -eq $saved) { continue }
        foreach ($setting in @('DefaultInboundAction', 'DefaultOutboundAction', 'LogBlocked')) {
          if ($saved[$name].Contains($setting) -and "$($current[$name][$setting])" -ne $saved[$name][$setting]) { return $false }
        }
        if ($saved[$name].Contains('LogMaxSizeKilobytes') -and $current[$name]['LogMaxSizeKilobytes'] -ne $saved[$name]['LogMaxSizeKilobytes']) { return $false }
      }
      return $true
    }
  }
  return $true
}
