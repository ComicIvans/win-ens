###############################################################################
# ProfileExecutor.ps1
# Functions to execute profiles, its groups and policies
###############################################################################

# Value of ScriptsEnabled in the configuration for a profile, one of its groups or one of its policies ($null if the
# configuration does not have it). Missing levels do not throw
function Get-ScriptsEnabledEntry {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter()]
    [string]$GroupName = '',
    [Parameter()]
    [string]$PolicyName = ''
  )
  $entry = Get-PropertyValue $script:Config 'ScriptsEnabled'
  foreach ($name in @($ProfileName, $GroupName, $PolicyName)) {
    if (-not $name) { break }
    if ($entry -isnot [System.Collections.IDictionary]) { return $null }
    $entry = $entry[$name]
  }
  return $entry
}

# State of one level of ScriptsEnabled: a dictionary (even without entries: then each of its policies is missing), or
# $true, is 'Enabled'; a missing entry is 'NotConfigured'; $false (or any other value) is 'Disabled'
function Get-ScriptsEnabledEntryState {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Entry
  )
  if ($null -eq $Entry) { return 'NotConfigured' }
  if ($Entry -is [System.Collections.IDictionary]) { return 'Enabled' }
  if ($Entry -eq $true) { return 'Enabled' }
  return 'Disabled'
}

# State of a profile, one of its groups or one of its policies in the configuration (ScriptsEnabled):
#   'Enabled'        enabled;
#   'Disabled'       set to false by the organisation (or a profile or group above it is);
#   'NotConfigured'  missing from the configuration, for example a group or policy added by an update of the tool
#                    when the configuration was not synchronised (a run that skips it ends with exit code 2)
function Get-ScriptsEnabledState {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter()]
    [string]$GroupName = '',
    [Parameter()]
    [string]$PolicyName = ''
  )
  # A profile or group set to true (instead of a dictionary of groups or policies) enables everything below it
  $profileEntry = Get-ScriptsEnabledEntry -ProfileName $ProfileName
  $state = Get-ScriptsEnabledEntryState $profileEntry
  if (-not $GroupName -or $state -eq 'Disabled') { return $state }
  if ($profileEntry -isnot [System.Collections.IDictionary] -and $state -eq 'Enabled') { return 'Enabled' }
  $groupEntry = Get-ScriptsEnabledEntry -ProfileName $ProfileName -GroupName $GroupName
  $state = Get-ScriptsEnabledEntryState $groupEntry
  if (-not $PolicyName -or $state -eq 'Disabled') { return $state }
  if ($groupEntry -isnot [System.Collections.IDictionary] -and $state -eq 'Enabled') { return 'Enabled' }
  $policyEntry = Get-ScriptsEnabledEntry -ProfileName $ProfileName -GroupName $GroupName -PolicyName $PolicyName
  if ($null -eq $policyEntry) { return 'NotConfigured' }
  # Same comparison as before the states existed: only true enables a policy
  if ($policyEntry -isnot [System.Array] -and $policyEntry -eq $true) { return 'Enabled' }
  return 'Disabled'
}

# Records a policy that was not executed because it is missing from the configuration (Info.NotConfigured, a list of
# 'Group/Policy'), once
function Add-NotConfiguredPolicy {
  param(
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter(Mandatory = $true)]
    [string]$PolicyName
  )
  if ($null -eq $script:Info) { return }
  # Get-PropertyValue returns an array as one object: it is assigned first, then enumerated
  $notConfigured = Get-PropertyValue $script:Info 'NotConfigured'
  $current = @(@($notConfigured) | Where-Object { $_ })
  $entry = "$GroupName/$PolicyName"
  if ($current -contains $entry) { return }
  $script:Info | Add-Member -NotePropertyName NotConfigured -NotePropertyValue ($current + @($entry)) -Force
}

# Records why a policy was not executed in its run information (PolicyInfo.SkipReason):
#   'NotConfigured'  missing from the configuration      'Disabled'       disabled in the configuration
#   'Exception'      justified exception (PolicyExceptions or virtual machine)
#   'NotApplicable'  without effect on this computer      'AccessRisk'     excluded to keep access to the computer
#   'NotInBackup'    not in the backup (restore, or apply without its backup)
#   'Missing'        in the backup, but its file no longer exists (restore)
function Set-PolicySkipReason {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$PolicyInfo,
    [Parameter(Mandatory = $true)]
    [string]$Reason
  )
  if ($null -eq $PolicyInfo) { return }
  $PolicyInfo | Add-Member -NotePropertyName SkipReason -NotePropertyValue $Reason -Force
}

# Run information of a policy of a group ($null if it has none)
function Get-GroupPolicyInfo {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$GroupMeta,
    [Parameter(Mandatory = $true)]
    [string]$PolicyName
  )
  $groupInfo = Get-PropertyValue $GroupMeta 'GroupInfo'
  $policies = Get-PropertyValue $groupInfo 'Policies'
  return (@($policies) | Where-Object { $_ -and (Get-PropertyValue $_ 'Name') -eq $PolicyName } | Select-Object -First 1)
}

# True if the policy is a justified exception without an alternative value: it is neither checked against the profile
# nor applied nor restored
function Test-JustifiedPolicyException {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$PolicyMeta
  )
  $exception = Get-PropertyValue $PolicyMeta 'Exception'
  return ($null -ne $exception -and -not [bool](Get-PropertyValue $exception 'HasValue'))
}

# Adds the runtime properties that every loaded policy has (see the shared interface of the reports):
#   Exception        set by Resolve-PolicyException ($null here)
#   NotApplicable    reason why the policy has no effect on this computer (AppliesTo, MinBuild/MaxBuild), or $null
#   RequiresRestart  whether its value only takes effect after a restart or a new logon
#   PendingReboot    set by the service policies when the value was written to the registry and needs a restart
function Add-PolicyRuntimeProperty {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )
  $system = Get-PropertyValue $script:Info 'System'
  $PolicyMeta | Add-Member -NotePropertyName Exception -NotePropertyValue $null -Force
  $PolicyMeta | Add-Member -NotePropertyName NotApplicable -NotePropertyValue (Get-PolicyNotApplicableReason -PolicyMeta $PolicyMeta -System $system) -Force
  $PolicyMeta | Add-Member -NotePropertyName RequiresRestart -NotePropertyValue ([bool](Get-PolicyRequiresRestart -PolicyMeta $PolicyMeta)) -Force
  $PolicyMeta | Add-Member -NotePropertyName PendingReboot -NotePropertyValue $false -Force
}

# Reads, without executing it, the metadata of a policy that is not executed (disabled or missing in the configuration,
# or of a group that is not executed), so that the evidence report can show its description and ENS measure. It is
# stored in GroupMeta.SkippedPolicies[<policy>]. A policy that cannot be read is only logged
function Add-SkippedPolicyMetadata {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter(Mandatory = $true)]
    [string]$ProfilePath,
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$GroupMeta,
    [Parameter(Mandatory = $true)]
    [string]$PolicyName
  )
  # Only the evidence report of a check uses it
  if ((Get-PropertyValue $script:Info 'Action') -ne 'Test') { return }
  if (-not (Test-HasProperty $GroupMeta 'SkippedPolicies') -or $null -eq $GroupMeta.SkippedPolicies) {
    $GroupMeta | Add-Member -NotePropertyName SkippedPolicies -NotePropertyValue ([ordered]@{}) -Force
  }
  try {
    $resolved = if (Test-SafeName $PolicyName) { Resolve-PolicyScript -ProfileName $ProfileName -GroupName $GroupName -PolicyName $PolicyName -ProfilePath $ProfilePath } else { $null }
    if (-not $resolved) { return }
    $meta = Import-PolicyDefinition -Path $resolved.Path -Config $script:Config
    if ($null -ne $meta) { $GroupMeta.SkippedPolicies[$PolicyName] = $meta }
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Show-Warning "[$GroupName] [$PolicyName] No se han podido leer los metadatos de la política, que no se ejecuta: $_" -NoConsole
  }
}

# Counts the result of the policies of the current profile execution and stores it in Info.Summary:
#   Compliant / NonCompliant  checked policies with / without the expected value (the alternative value of an
#                             exception, when it has one)
#   NotChecked                policies that were not checked (disabled, missing from the configuration, excluded or
#                             failed), including those of the groups that were not executed
#   Exceptions                justified exceptions without an alternative value
#   NotApplicable             policies without effect on this computer
#   ManualActions             pending manual actions
#   NotConfigured             policies missing from the configuration (Info.NotConfigured)
function Update-RunSummary {
  $summary = [ordered]@{ Compliant = 0; NonCompliant = 0; NotChecked = 0; Exceptions = 0; NotApplicable = 0; ManualActions = 0; NotConfigured = 0 }
  foreach ($groupName in @($script:GroupMetaStore.Keys)) {
    $groupMeta = $script:GroupMetaStore[$groupName]
    $groupInfo = Get-PropertyValue $groupMeta 'GroupInfo'
    $policyList = Get-PropertyValue $groupInfo 'Policies'
    $policies = @(@($policyList) | Where-Object { $_ })
    $groupStore = $script:PolicyMetaStore[$groupName]
    if ($policies.Count -eq 0) {
      # A group that was not executed has no run information for its policies
      $skipped = Get-PropertyValue $groupMeta 'SkippedPolicies'
      if ($skipped) { $summary.NotChecked += @($skipped.Keys).Count }
      continue
    }
    foreach ($policyInfo in $policies) {
      $name = "$(Get-PropertyValue $policyInfo 'Name')"
      $meta = if ($groupStore -and $groupStore.Contains($name)) { $groupStore[$name] } else { $null }
      $notApplicable = Get-PropertyValue $meta 'NotApplicable'
      if ($meta -and $notApplicable) { $summary.NotApplicable++ }
      elseif ($meta -and (Test-JustifiedPolicyException $meta)) { $summary.Exceptions++ }
      elseif ($meta -and (Get-PropertyValue $meta 'Initialized')) {
        if (Get-PropertyValue $meta 'IsValid') { $summary.Compliant++ } else { $summary.NonCompliant++ }
      }
      else { $summary.NotChecked++ }
    }
  }
  $manualActions = Get-PropertyValue $script:Info 'ManualActions'
  $summary.ManualActions = @(@($manualActions) | Where-Object { $_ }).Count
  $notConfigured = Get-PropertyValue $script:Info 'NotConfigured'
  $summary.NotConfigured = @(@($notConfigured) | Where-Object { $_ }).Count
  $script:Info | Add-Member -NotePropertyName Summary -NotePropertyValue ([PSCustomObject]$summary) -Force
}

# Ends the execution of a profile: fills the summary and sets its status, 'Completed', or 'CompletedWithErrors' when
# errors were recorded and the execution went on (StopOnProfileError disabled)
function Complete-ProfileInfo {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$ProfileInfo
  )
  Update-RunSummary
  $ProfileInfo.Status = if ((Get-ExecutionErrorCount) -gt 0) { 'CompletedWithErrors' } else { 'Completed' }
  Save-GlobalInfo
}

# Who manages this computer (domain, Microsoft Entra ID, MDM), as text for the messages. Empty when it is not managed.
# Taken from the system checks of the execution, or checked now when they did not run (restore)
function Get-ComputerManagedBy {
  $system = Get-PropertyValue $script:Info 'System'
  $management = Get-PropertyValue $system 'Management'
  if ($null -eq $system) {
    try {
      $management = Get-ComputerManagement
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      $management = $null
    }
  }
  $domain = Get-PropertyValue $management 'Domain'
  if ($domain) { "el dominio '$domain'" }
  if (Get-PropertyValue $management 'EntraJoined') { 'Microsoft Entra ID' }
  if (Get-PropertyValue $management 'Mdm') { 'una MDM (por ejemplo, Intune)' }
}

# Accounts of this computer that sign in with a Microsoft account or a Microsoft Entra ID account, and a marker when
# the computer is joined to Microsoft Entra ID. A detection that fails reports nothing
function Get-MicrosoftAccountUse {
  try {
    if (Get-Command -Name Get-LocalUser -ErrorAction SilentlyContinue) {
      foreach ($user in @(Get-LocalUser -ErrorAction Stop)) {
        $source = "$(Get-PropertyValue $user 'PrincipalSource')"
        if ($source -in @('MicrosoftAccount', 'AzureAD') -and (Get-PropertyValue $user 'Enabled') -ne $false) { "$(Get-PropertyValue $user 'Name')" }
      }
    }
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Write-Verbose "No se han podido revisar las cuentas locales: $_"
  }
  $management = Get-PropertyValue (Get-PropertyValue $script:Info 'System') 'Management'
  if (Get-PropertyValue $management 'EntraJoined') { 'equipo unido a Microsoft Entra ID' }
}

# Names of the mobile broadband (WWAN) network adapters of this computer. A detection that fails reports nothing
function Get-MobileBroadbandAdapter {
  try {
    if (-not (Get-Command -Name Get-NetAdapter -ErrorAction SilentlyContinue)) { return }
    foreach ($adapter in @(Get-NetAdapter -ErrorAction Stop)) {
      if ("$(Get-PropertyValue $adapter 'MediaType')" -match 'Wireless WAN' -or "$(Get-PropertyValue $adapter 'PhysicalMediaType')" -match 'Wireless WAN') {
        "$(Get-PropertyValue $adapter 'Name')"
      }
    }
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Write-Verbose "No se han podido revisar los adaptadores de red: $_"
  }
}

# Warns, before a maximum password age is applied, about the enabled local accounts whose password would expire as
# soon as it is applied (Get-PasswordAgeExpiryWarning, LocalAccounts.ps1)
function Show-PasswordExpiryWarning {
  param(
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter(Mandatory = $true)]
    [string]$PolicyName,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )
  if (-not (Get-Command -Name Get-PasswordAgeExpiryWarning -ErrorAction SilentlyContinue)) { return }
  $days = "$(Get-PropertyValue $PolicyMeta 'ExpectedValue')".Trim()
  if ($days -notmatch '\A\d+\z' -or [long]$days -le 0) { return }
  try {
    $accounts = @(Get-PasswordAgeExpiryWarning -MaximumAgeDays ([int]$days) | Where-Object { $null -ne $_ })
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Show-Warning "[$GroupName] [$PolicyName] No se ha podido comprobar qué contraseñas caducarían al aplicar la política: $_" -NoConsole
    return
  }
  if ($accounts.Count -eq 0) { return }
  $names = @($accounts | ForEach-Object { $accountName = Get-PropertyValue $_ 'Name'; if ($accountName) { "$accountName" } else { "$_" } })
  Show-Warning "[$GroupName] [$PolicyName] Con una vigencia máxima de $days días, la contraseña de $($accounts.Count) cuenta(s) habilitada(s) caducará en cuanto se aplique el perfil: $($names -join ', '). Sus usuarios tendrán que cambiarla en el siguiente inicio de sesión."
}

# Checks, before changing the computer (Set or Restore), whether it is managed by a domain, Microsoft Entra ID or an
# MDM, whose policies can overwrite the changes of the tool or conflict with them. On a managed computer a warning is
# shown and:
# - with -Force, the execution goes on;
# - a non-interactive execution without -Force is cancelled (exit code 1);
# - an interactive execution goes on, and Text holds what to add to its confirmation question.
# -ActionText completes the sentence 'No se <ActionText> en un equipo gestionado...'. Returns @{ Continue; Text }
function Resolve-ManagedComputerChange {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter(Mandatory = $true)]
    [string]$ActionText
  )
  $result = [PSCustomObject]@{ Continue = $true; Text = '' }
  $managedBy = @(Get-ComputerManagedBy)
  if ($managedBy.Count -eq 0) { return $result }
  $managedList = $managedBy -join ', '
  Show-Warning "[$ProfileName] El equipo está gestionado por $managedList. Sus directivas pueden sobrescribir los cambios de la herramienta o entrar en conflicto con ellos: lo recomendable es aplicar la configuración desde esa gestión (GPO, Intune...)."
  if ($script:Info.Force) {
    Show-Warning "[$ProfileName] Se continúa en el equipo gestionado porque se ha indicado -Force."
    return $result
  }
  if (-not $script:Info.Interactive) {
    Show-Error "[$ProfileName] No se $ActionText en un equipo gestionado sin confirmación. Ejecuta de nuevo con -Force para hacerlo igualmente."
    $result.Continue = $false
    return $result
  }
  $result.Text = ", que está gestionado por $managedList (sus directivas pueden revertir los cambios)"
  return $result
}

# Planned policies that still do not have the expected value (Set) or the value of the backup (Restore) after the
# final verification pass. Policies already reported as manual actions, skipped or aborted are left out
function Get-UnverifiedPolicy {
  param(
    [Parameter()]
    [object[]]$Groups = @()
  )
  $isRestore = (Get-PropertyValue $script:Info 'Action') -eq 'Restore'
  $manualActionList = Get-PropertyValue $script:Info 'ManualActions'
  $manualActions = @(@($manualActionList) | Where-Object { $_ })
  foreach ($g in $Groups) {
    $groupMeta = $script:GroupMetaStore[$g.Name]
    $groupStore = $script:PolicyMetaStore[$g.Name]
    if ($null -eq $groupMeta -or $null -eq $groupStore) { continue }
    $planned = Get-PropertyValue $groupMeta 'Planned'
    $names = if ($null -ne $planned) { @($planned.Keys) } else { @($groupStore.Keys) }
    foreach ($name in $names) {
      $meta = $groupStore[$name]
      if ($null -eq $meta -or -not (Get-PropertyValue $meta 'Initialized')) { continue }
      if (@($manualActions | Where-Object { $_.Group -eq $g.Name -and $_.Policy -eq $name }).Count -gt 0) { continue }
      $policyInfo = Get-GroupPolicyInfo -GroupMeta $groupMeta -PolicyName $name
      if ($policyInfo -and (Get-PropertyValue $policyInfo 'Status') -in @('Skipped', 'Aborted')) { continue }
      $failed = if ($isRestore) {
        (Get-PropertyValue $meta 'RestorePending') -eq $true
      }
      else {
        # A value written that only takes effect after a restart (PendingReboot, set by the service policies) is not a failure
        -not (Get-PropertyValue $meta 'IsValid') -and -not (Get-PropertyValue $meta 'RequiresManualAction') -and -not (Get-PropertyValue $meta 'NotApplicable') -and
        (Get-PropertyValue $meta 'PendingReboot') -ne $true
      }
      if ($failed) { [PSCustomObject]@{ Group = $g.Name; Name = $name } }
    }
  }
}

# Returns the number of policies planned to change (Set) or to be restored (Restore) in the given groups
function Get-PlannedPolicyCount {
  param(
    [Parameter()]
    [object[]]$Groups = @()
  )
  $count = 0
  foreach ($g in $Groups) {
    $planned = Get-PropertyValue $script:GroupMetaStore[$g.Name] 'Planned'
    if ($planned) { $count += $planned.Count }
  }
  return $count
}

# Asks the user to confirm. Non-interactive executions do not ask
function Confirm-ProfileStep {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Message
  )
  if (-not $script:Info.Interactive) { return $true }
  if (Get-Command -Name Confirm-Execution -ErrorAction SilentlyContinue) {
    return (Confirm-Execution -Message $Message)
  }
  return $true
}

# Excludes from the plan the policies that could cut off the access to this computer or break something it uses.
# Policies are tagged with AccessRisk:
#   'RemoteDesktop' / 'RemoteAccess'  remote access of this session (only when running in a Remote Desktop session)
#   'VirtualMachine'                  integration of this virtual machine with its hypervisor (only on a virtual
#                                     machine, and only when VirtualMachineExceptions is false: otherwise they are
#                                     justified exceptions and are not planned)
#   'MicrosoftAccount'                sign-in of the Microsoft or Microsoft Entra ID accounts this computer uses
#   'MobileBroadband'                 mobile broadband (WWAN) adapters of this computer
#   'IrreversibleRemoval'             removal of apps, capabilities or optional features of Windows, which the tool
#                                     cannot reinstall (always, except in a restore, which never removes anything)
#   'SystemFileAcl'                   permissions of system files that Windows Update and SFC need (always)
# Each situation is only checked when a planned policy has that tag. Interactive executions ask; non-interactive ones
# exclude them unless -Force is used. Returns 'Continue' or 'Cancel'
function Resolve-AccessRiskPolicies {
  param(
    [Parameter()]
    [object[]]$Groups = @()
  )

  $risky = @(foreach ($g in $Groups) {
      $planned = Get-PropertyValue $script:GroupMetaStore[$g.Name] 'Planned'
      $groupPolicies = $script:PolicyMetaStore[$g.Name]
      if ($null -eq $planned -or $null -eq $groupPolicies) { continue }
      foreach ($name in @($planned.Keys)) {
        $policyMeta = $groupPolicies[$name]
        $accessRisk = Get-PropertyValue $policyMeta 'AccessRisk'
        # A restore cannot reinstall the removed components (it only reports them), so it removes nothing
        if ("$accessRisk" -eq 'IrreversibleRemoval' -and $script:Info.Action -eq 'Restore') { continue }
        if ($accessRisk) {
          [PSCustomObject]@{ Group = $g.Name; Name = $name; Risk = "$accessRisk"; Description = (Get-PropertyValue $policyMeta 'Description') }
        }
      }
    })
  if ($risky.Count -eq 0) { return 'Continue' }

  $risks = @($risky | ForEach-Object { $_.Risk } | Select-Object -Unique)
  $remoteSession = (($risks -contains 'RemoteDesktop') -or ($risks -contains 'RemoteAccess')) -and (Test-RemoteDesktopSession)
  $platform = if ($risks -contains 'VirtualMachine') { Get-VirtualizationPlatform } else { $null }
  # @() around the 'if': assigning its result would unroll a list of one element
  $microsoftAccounts = @(if ($risks -contains 'MicrosoftAccount') { Get-MicrosoftAccountUse })
  $mobileAdapters = @(if ($risks -contains 'MobileBroadband') { Get-MobileBroadbandAdapter })
  $affected = @($risky | Where-Object {
      ($_.Risk -in @('RemoteDesktop', 'RemoteAccess') -and $remoteSession) -or
      ($_.Risk -eq 'VirtualMachine' -and $platform) -or
      ($_.Risk -eq 'MicrosoftAccount' -and $microsoftAccounts.Count -gt 0) -or
      ($_.Risk -eq 'MobileBroadband' -and $mobileAdapters.Count -gt 0) -or
      # Their effect does not depend on how this computer is used: they are always confirmed
      ($_.Risk -in @('IrreversibleRemoval', 'SystemFileAcl'))
    })
  if ($affected.Count -eq 0) { return 'Continue' }
  $affectedRisks = @($affected | ForEach-Object { $_.Risk } | Select-Object -Unique)

  Write-Host ""
  if ($remoteSession -and ($affectedRisks -contains 'RemoteDesktop' -or $affectedRisks -contains 'RemoteAccess')) {
    Show-Warning "Se está ejecutando en una sesión de Escritorio remoto y el perfil incluye políticas que pueden impedir el acceso por Escritorio remoto (servicios, permisos, cortafuegos o cuentas con contraseña en blanco). La sesión actual normalmente se mantiene, pero no podrás volver a conectarte tras desconectarte o reiniciar."
  }
  if ($platform -and $affectedRisks -contains 'VirtualMachine') {
    Show-Warning "Este equipo es una máquina virtual ($platform) y el perfil deshabilita los servicios de integración con el hipervisor (apagado ordenado, sincronización horaria, intercambio de datos, copias de seguridad del host...)."
  }
  if ($affectedRisks -contains 'MicrosoftAccount') {
    Show-Warning "Este equipo usa cuentas Microsoft o de Microsoft Entra ID ($($microsoftAccounts -join ', ')) y el perfil deshabilita servicios que necesitan para iniciar sesión: esas cuentas podrían dejar de poder iniciar sesión."
  }
  if ($affectedRisks -contains 'MobileBroadband') {
    Show-Warning "Este equipo tiene adaptadores de banda ancha móvil ($($mobileAdapters -join ', ')) y el perfil deshabilita el servicio que los configura: dejarán de funcionar."
  }
  if ($affectedRisks -contains 'IrreversibleRemoval') {
    Show-Warning "Se eliminarán aplicaciones, capacidades o características de Windows. No se pueden restaurar con la herramienta (habrá que reinstalarlas)."
  }
  if ($affectedRisks -contains 'SystemFileAcl') {
    Show-Warning "Se cambiarán los permisos de archivos del sistema; TrustedInstaller perderá el acceso y Windows Update o SFC podrían fallar al actualizar esos archivos."
  }
  Show-Warning "Políticas afectadas:"
  foreach ($p in $affected) {
    Show-Warning "  - [$($p.Group)] [$($p.Name)] $($p.Description)"
  }

  $decision = 'Exclude'
  if ($script:Info.Force) {
    $decision = 'Apply'
  }
  elseif ($script:Info.Interactive -and -not $script:Info.WhatIf) {
    Write-Host ""
    Write-Host "1) Excluir estas políticas de esta ejecución (recomendado)" -ForegroundColor DarkCyan
    Write-Host "2) Aplicarlas igualmente" -ForegroundColor DarkCyan
    Write-Host "3) Cancelar" -ForegroundColor DarkCyan
    while ($true) {
      $answer = "$(Read-Host -Prompt 'Elige una opción (1-3)')".Trim()
      if ($answer -eq '1') { $decision = 'Exclude'; break }
      if ($answer -eq '2') { $decision = 'Apply'; break }
      if ($answer -eq '3') { return 'Cancel' }
      Write-Host "Selección no válida." -ForegroundColor Yellow
    }
  }

  if ($decision -eq 'Apply') {
    Show-Warning "Se aplicarán también las políticas que pueden cortar el acceso al equipo o romper lo que utiliza."
    return 'Continue'
  }

  # A simulation changes nothing: the removals and the permission changes stay in its plan, so that it lists them
  # (the Test action of those policies shows what would be removed or changed)
  $excluded = @($affected)
  if ($script:Info.WhatIf) {
    $simulated = @($affected | Where-Object { $_.Risk -in @('IrreversibleRemoval', 'SystemFileAcl') })
    if ($simulated.Count -gt 0) {
      $excluded = @($affected | Where-Object { $_.Risk -notin @('IrreversibleRemoval', 'SystemFileAcl') })
      Show-Info "Simulación: se muestran también los cambios de $($simulated.Count) política(s) que eliminan componentes de Windows o cambian permisos de archivos del sistema. Al aplicar el perfil habrá que confirmarlos (o usar -Force en una ejecución no interactiva)."
    }
    if ($excluded.Count -eq 0) { return 'Continue' }
  }

  foreach ($p in $excluded) {
    [void]$script:GroupMetaStore[$p.Group].Planned.Remove($p.Name)
    # The excluded policy is not run: its status and, if nothing else is planned, the status of its group are final
    $groupInfo = $script:GroupMetaStore[$p.Group].GroupInfo
    $excludedInfo = $groupInfo.Policies | Where-Object { $_.Name -eq $p.Name } | Select-Object -First 1
    if ($excludedInfo) {
      $excludedInfo.Status = 'Skipped'
      Set-PolicySkipReason -PolicyInfo $excludedInfo -Reason 'AccessRisk'
    }
    if ($script:GroupMetaStore[$p.Group].Planned.Count -eq 0) { $groupInfo.Status = 'Completed' }
    $reason = switch ($p.Risk) {
      { $_ -in @('RemoteDesktop', 'RemoteAccess') } { "No se ha aplicado para no perder el acceso por Escritorio remoto. Aplícala desde la consola local o ejecuta de nuevo con -Force." }
      'MicrosoftAccount' { "No se ha aplicado para no impedir el inicio de sesión de las cuentas Microsoft o de Microsoft Entra ID de este equipo. Aplícala cuando no se usen, o ejecuta de nuevo con -Force." }
      'MobileBroadband' { "No se ha aplicado porque el equipo tiene adaptadores de banda ancha móvil que dejarían de funcionar. Aplícala si no se usan, o ejecuta de nuevo con -Force." }
      'IrreversibleRemoval' { "No se ha aplicado porque elimina componentes de Windows que la herramienta no puede reinstalar. Revisa la lista y aplícala de forma interactiva, o ejecuta de nuevo con -Force." }
      'SystemFileAcl' { "No se ha aplicado porque cambia los permisos de archivos del sistema, lo que puede impedir que Windows Update o SFC los actualicen. Aplícala de forma interactiva si lo aceptas, o ejecuta de nuevo con -Force." }
      default { "No se ha aplicado para no romper la integración de la máquina virtual con el hipervisor. Aplícala si el entorno lo permite ejecutando de nuevo con -Force." }
    }
    Add-ManualAction -GroupName $p.Group -PolicyName $p.Name -Reason $reason
  }
  Show-Warning "Se han excluido $($excluded.Count) política(s) de esta ejecución. Al final se mostrarán como pendientes."
  return 'Continue'
}

# Shows the policies that are going to change, reusing each policy's Test action
function Show-PlannedChanges {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter(Mandatory = $true)]
    [string]$ProfilePath,
    [Parameter()]
    [object[]]$Groups = @()
  )

  Show-Header3Lines "CAMBIOS PREVISTOS"
  $count = Get-PlannedPolicyCount -Groups $Groups
  if ($count -eq 0) {
    if (@($script:Info.ManualActions | Where-Object { $_ }).Count -gt 0) {
      Show-Info "[$ProfileName] No hay cambios que la herramienta pueda aplicar. Al final se mostrarán las acciones manuales pendientes."
    }
    else {
      Show-Success "[$ProfileName] El equipo ya cumple con el perfil: no hay cambios que aplicar."
    }
    return
  }
  foreach ($g in $Groups) {
    Invoke-Group -ProfileName $ProfileName -ProfilePath $ProfilePath -GroupName $g.Name -GroupMeta $script:GroupMetaStore[$g.Name] -Manifest $g -Action "Test"
  }
  Write-Host ""
  Show-Info "[$ProfileName] Se ajustarán $count política(s): se aplicará el valor de la columna 'Esperado' en lugar del de 'Actual'."
}

# Creates a backup folder with its metadata and runs the Backup action of every group. Returns the metadata object
function Invoke-BackupPhase {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter(Mandatory = $true)]
    [string]$ProfilePath,
    [Parameter()]
    [object[]]$Groups = @(),
    [Parameter(Mandatory = $true)]
    [string]$FolderPath,
    [Parameter(Mandatory = $true)]
    [System.Collections.IDictionary]$Metadata
  )

  New-Item -Path $FolderPath -ItemType Directory -Force | Out-Null
  Save-BackupMetadata -FolderPath $FolderPath -Metadata $Metadata

  try {
    foreach ($g in $Groups) {
      $groupName = $g.Name
      try {
        Show-Info -Message "[$GroupName] Realizando copia de respaldo..."
        Invoke-Group -ProfileName $ProfileName -ProfilePath $ProfilePath -GroupName $groupName -GroupMeta $script:GroupMetaStore[$groupName] -Manifest $g -Action "Backup"
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        $script:GroupMetaStore[$groupName].GroupInfo.Status = 'Aborted'
        Save-GlobalInfo
        Exit-WithError "[$ProfileName] Ha ocurrido un problema realizando la copia de respaldo del grupo '$groupName': $_"
        continue
      }
      Show-Success -Message "[$GroupName] Copia de respaldo realizada." -NoConsole
    }
  }
  catch {
    $phaseError = $_
    if (Test-WinEnsExit $phaseError) {
      # Exit-WithError removes the empty backup folder before the 'finally' block of Invoke-Group has closed and
      # removed the empty file of the group whose backup failed. Now that it is closed, the folder is checked again
      try { Remove-EmptyBackupFolder -FolderPath $FolderPath } catch { Write-Verbose "No se ha podido eliminar la carpeta de respaldo vacía '$FolderPath': $_" }
    }
    throw $phaseError
  }

  Complete-BackupMetadata -FolderPath $FolderPath -Metadata $Metadata -GroupOrder @($Groups | ForEach-Object { $_.Name })
}

# Function to execute a profile
function Invoke-Profile {
  param (
    [Parameter(Mandatory = $true)]
    [string]$ProfileName
  )

  # Reset the state of any previous run in this session (the interactive menu can run several actions)
  $script:SecpolLines = $null
  $script:AuditPolicyLines = $null
  $script:GroupMetaStore = [ordered]@{}
  $script:PolicyMetaStore = [ordered]@{}
  $script:Info.Profile = $null
  # Info.Error is always a list
  Set-WinEnsInfoError -Value @()
  $script:Info.ManualActions = @()
  $script:Info.PlannedChanges = 0
  $script:Info | Add-Member -NotePropertyName AppliedChanges -NotePropertyValue 0 -Force
  # Policies and groups skipped because they are missing from the configuration ('Group/Policy'), and the counters of
  # the result (Update-RunSummary)
  $script:Info | Add-Member -NotePropertyName NotConfigured -NotePropertyValue @() -Force
  $script:Info | Add-Member -NotePropertyName Summary -NotePropertyValue $null -Force
  # Services disabled by Set that keep running until the computer restarts (Policy.Service)
  $script:Info | Add-Member -NotePropertyName ServicesPendingRestart -NotePropertyValue @() -Force

  # Restart still pending from a previous application or restore: some values may not be in effect yet
  $pendingRestart = $null
  if ($script:PendingRestartPath) {
    try {
      $pendingRestart = Get-PendingRestartMarker -Path $script:PendingRestartPath
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      Show-Warning "No se ha podido comprobar si hay un reinicio pendiente: $_" -NoConsole
    }
  }
  # Saved with the date as ISO 8601 text (Windows PowerShell would serialize a DateTime as '\/Date(...)\/')
  Set-InfoPendingRestart -Marker $pendingRestart

  # A version of Windows that no longer receives security updates (checked before the profile) is a pending manual
  # action. A version that only receives them with ESU is just a warning, because enrollment cannot be checked
  $support = Get-PropertyValue (Get-PropertyValue $script:Info 'System') 'Support'
  if ($script:Info.Action -ne 'Restore' -and $support -and (Get-PropertyValue $support 'Status') -eq 'Unsupported') {
    Add-ManualAction -GroupName 'Sistema' -PolicyName 'Windows_Support' -Reason "$(Get-PropertyValue $support 'Message')"
  }

  # User hives left mounted by an interrupted execution
  try {
    Clear-StaleUserHiveMount
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Show-Warning "No se han podido revisar los registros de usuario montados: $_" -NoConsole
  }

  $isSet = $script:Info.Action -eq "Set"
  $isRestore = $script:Info.Action -eq "Restore"
  $isWhatIf = $isSet -and [bool]$script:Info.WhatIf

  # Load the profile's info object
  $profilePath = Join-Path (Get-ProfilesRootPath) $ProfileName
  if (-not (Test-SafeName $ProfileName) -or -not (Test-Path -LiteralPath $profilePath -PathType Container)) {
    Exit-WithError "[$ProfileName] No se encontró la carpeta del perfil."
    return
  }

  # Object with profile's execution information
  $ProfileInfo = [PSCustomObject]@{
    Name   = $ProfileName
    Status = 'Pending'
    Groups = @()  # Will contain references to Info objects of each group
  }

  # Check if profile is enabled. A restore does not depend on the current configuration
  if (-not $isRestore -and -not (Get-ScriptsEnabledEntry -ProfileName $ProfileName)) {
    $ProfileInfo.Status = 'Skipped'
    # The skipped profile is recorded in the run information
    $script:Info.Profile = $ProfileInfo
    Show-Info -Message "[$ProfileName] Perfil no presente en la configuración. Saltando ejecución."
    Save-GlobalInfo
    return
  }

  $script:Info.Profile = $ProfileInfo
  $ProfileInfo.Status = 'Running'
  Save-GlobalInfo

  # Header
  $headerSuffix = if ($isWhatIf) { " (SIMULACIÓN)" } else { "" }
  Show-Header3Lines "PERFIL $($ProfileName.Replace('_', ' ').ToUpper())$headerSuffix"
  Show-Info -Message "[$ProfileName] Ejecutando la acción '$($script:Info.Action)'." -NoConsole

  # Groups and policies to execute: the profile manifest, or the content of the backup for a restore
  $profileManifest = Get-ProfileManifest -ProfileName $ProfileName
  # Guide the profile follows, shown and recorded in the reports
  $baseline = Get-PropertyValue $profileManifest 'Baseline'
  if ($baseline) {
    $ProfileInfo | Add-Member -NotePropertyName Baseline -NotePropertyValue $baseline -Force
    $edition = Get-PropertyValue $baseline 'Edition'
    $editionText = if ($edition) { ", $edition" } else { '' }
    Show-Info "[$ProfileName] Guía de referencia: $(Get-PropertyValue $baseline 'Guide')$editionText (categoría $(Get-PropertyValue $baseline 'Category'), información $(Get-PropertyValue $baseline 'Information'))."
  }
  if ($isRestore) {
    try {
      $groups = @(Get-RestorePlan -FolderPath $script:BackupFolderPath -Manifest $profileManifest)
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      Exit-WithError "[$ProfileName] No se ha podido leer la copia de seguridad: $_" -Code -2
      return
    }
  }
  else {
    # The manifest is the list of policies the profile requires: if any of them is missing (an incomplete copy of the
    # tool), the result and the evidence report would leave it out, and a Test could end as compliant
    # Get-PropertyValue returns an array as one object: it is assigned first, then enumerated
    $manifestMissing = Get-PropertyValue $profileManifest 'Missing'
    $missingPolicies = @(@($manifestMissing) | Where-Object { $_ })
    if ($missingPolicies.Count -gt 0) {
      $ProfileInfo.Status = 'Cancelled'
      Save-GlobalInfo
      Exit-WithError "[$ProfileName] Faltan $($missingPolicies.Count) políticas del perfil, que no existen ni en el perfil ni en el catálogo de políticas ($($missingPolicies -join ', ')). La copia de la herramienta está incompleta: vuelve a descargarla."
      return
    }
    $manifestGroups = Get-PropertyValue $profileManifest 'Groups'
    $groups = @(@($manifestGroups) | Where-Object { $null -ne $_ })
  }

  if ($groups.Count -eq 0) {
    if ($isRestore) {
      Show-Warning "[$ProfileName] La copia de seguridad no contiene ninguna política. No se ejecutará ninguna acción."
    }
    else {
      Show-Warning "[$ProfileName] No se encontraron grupos en el manifest del perfil. No se ejecutará ninguna acción."
    }
  }
  else {
    # First iteration: Initialize all groups and policies
    foreach ($g in $groups) {
      $groupName = $g.Name
      try {
        Show-Info -Message "[$GroupName] Inicializando grupo..."
        $script:GroupMetaStore[$groupName] = [PSCustomObject]@{
          Name               = $groupName
          ShouldExecute      = $true
          Initialized        = $false
          BackupFilePath     = $null
          Backup             = $null
          Planned            = $null   # Policies to change (Set) or restore (Restore) in this execution
          PreRestoreFilePath = $null
          PreRestoreBackup   = $null
          # Backup being written by the Backup action (Backup, or PreRestoreBackup when restoring), its file and its
          # open stream and writer. $null outside the Backup action (see Save-Backup)
          ActiveBackup       = $null
          ActiveBackupPath   = $null
          BackupStream       = $null
          BackupWriter       = $null
          # Metadata of the policies that are not executed (disabled or missing in the configuration, or of a group
          # that is not executed), read without executing them for the evidence report (Add-SkippedPolicyMetadata)
          SkippedPolicies    = [ordered]@{}
          GroupInfo          = [PSCustomObject]@{
            Name       = $GroupName
            Status     = 'Pending'
            # Why the group was not executed: 'NotConfigured', 'Disabled' or 'NoEnabledPolicies' ($null otherwise)
            SkipReason = $null
            Policies   = @()  # Here we will store references to the Info objects of each policy
          }
        }
        $ProfileInfo.Groups += $script:GroupMetaStore[$groupName].GroupInfo
        Invoke-Group -ProfileName $ProfileName -ProfilePath $profilePath -GroupName $groupName -GroupMeta $script:GroupMetaStore[$groupName] -Manifest $g -Action "Initialize"
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        if ($script:GroupMetaStore[$groupName]) { $script:GroupMetaStore[$groupName].GroupInfo.Status = 'Aborted' }
        Save-GlobalInfo
        Exit-WithError "[$ProfileName] Ha ocurrido un problema inicializando el grupo '$groupName': $_"
        continue
      }
      Show-Success -Message "[$GroupName] Grupo inicializado." -NoConsole
    }

    # Filter groups that should be executed and have been initialized
    $ExecutableGroups = @($groups | Where-Object {
        $groupName = $_.Name
        $script:GroupMetaStore[$groupName] -and $script:GroupMetaStore[$groupName].ShouldExecute -and $script:GroupMetaStore[$groupName].Initialized
      })

    if ($isSet) {
      # Plan: only the policies that do not comply are changed (and backed up)
      foreach ($g in $ExecutableGroups) {
        $planned = [ordered]@{}
        foreach ($name in $script:PolicyMetaStore[$g.Name].Keys) {
          $policyMeta = $script:PolicyMetaStore[$g.Name][$name]
          if (-not $policyMeta.Initialized -or $policyMeta.IsValid) { continue }
          # Policies without effect on this computer stay as they are
          $notApplicable = Get-PropertyValue $policyMeta 'NotApplicable'
          if ($notApplicable) {
            Set-PolicySkipReason -PolicyInfo (Get-GroupPolicyInfo -GroupMeta $script:GroupMetaStore[$g.Name] -PolicyName $name) -Reason 'NotApplicable'
            Show-Info "[$($g.Name)] [$name] $notApplicable`: no se ajustará." -NoConsole
            continue
          }
          # Justified exceptions of the organisation are not applied
          if (Test-JustifiedPolicyException $policyMeta) {
            Set-PolicySkipReason -PolicyInfo (Get-GroupPolicyInfo -GroupMeta $script:GroupMetaStore[$g.Name] -PolicyName $name) -Reason 'Exception'
            Show-Info "[$($g.Name)] [$name] Excepción justificada ($(Get-PropertyValue $policyMeta.Exception 'Justification')): no se ajustará."
            continue
          }
          if (Get-PropertyValue $policyMeta 'ManualActionOnly') {
            # The tool cannot change anything for this policy: it is reported as a manual action and it is not
            # counted as a change (no backup, restore point or restart notice for it)
            Add-ManualAction -GroupName $g.Name -PolicyName $name -Reason "$(Get-PropertyValue $policyMeta 'ManualActionReason')"
            continue
          }
          $planned[$name] = $true
          # Information the operator needs before the policy is applied (for example, a generic value that should be customised)
          $setNotice = Get-PropertyValue $policyMeta 'SetNotice'
          if ($setNotice) {
            Show-Warning "[$($g.Name)] [$name] $setNotice"
          }
          # A maximum password age can make the passwords of some accounts expire as soon as it is applied
          if ((Get-PropertyValue $policyMeta 'Type') -eq 'Security' -and (Get-PropertyValue $policyMeta 'Property') -eq 'MaximumPasswordAge') {
            Show-PasswordExpiryWarning -GroupName $g.Name -PolicyName $name -PolicyMeta $policyMeta
          }
        }
        $script:GroupMetaStore[$g.Name].Planned = $planned
      }

      if ((Resolve-AccessRiskPolicies -Groups $ExecutableGroups) -eq 'Cancel') {
        $ProfileInfo.Status = 'Cancelled'
        Save-GlobalInfo
        return
      }

      $ExecutableGroups = @($ExecutableGroups | Where-Object { $script:GroupMetaStore[$_.Name].Planned.Count -gt 0 })
      $script:Info.PlannedChanges = Get-PlannedPolicyCount -Groups $ExecutableGroups
      Save-GlobalInfo

      Show-PlannedChanges -ProfileName $ProfileName -ProfilePath $profilePath -Groups $ExecutableGroups

      if ($isWhatIf -or $script:Info.PlannedChanges -eq 0) {
        if ($isWhatIf) {
          Show-Info "[$ProfileName] Simulación: no se ha modificado nada en el equipo."
        }
        Complete-ProfileInfo -ProfileInfo $ProfileInfo
        return
      }

      # The policies of a domain, Microsoft Entra ID or an MDM can overwrite the changes or conflict with them
      $managed = Resolve-ManagedComputerChange -ProfileName $ProfileName -ActionText 'aplicará el perfil'
      if (-not $managed.Continue) {
        $ProfileInfo.Status = 'Cancelled'
        Save-GlobalInfo
        return
      }

      if (-not (Confirm-ProfileStep "Se van a aplicar $($script:Info.PlannedChanges) cambio(s) del perfil '$ProfileName' en este equipo$($managed.Text). Antes se creará una copia de seguridad de los valores actuales$(if (Get-PropertyValue $script:Config 'CreateRestorePoint') { ' y un punto de restauración del sistema' }).")) {
        $ProfileInfo.Status = 'Cancelled'
        Save-GlobalInfo
        return
      }

      # System restore point, as a last resort if the tool itself cannot restore the computer
      if (Get-PropertyValue $script:Config 'CreateRestorePoint') {
        Show-Info "[$ProfileName] Creando un punto de restauración del sistema..."
        $restorePoint = New-SystemRestorePoint -Description "WIN-ENS: antes de aplicar el perfil $ProfileName"
        if (Get-PropertyValue $restorePoint 'Created') {
          Show-Success "[$ProfileName] $(Get-PropertyValue $restorePoint 'Message')"
        }
        else {
          Show-Warning "[$ProfileName] No hay un punto de restauración nuevo. $(Get-PropertyValue $restorePoint 'Message') La copia de seguridad de la herramienta se creará igualmente."
          if (-not (Confirm-ProfileStep "¿Continuar sin un punto de restauración nuevo?")) {
            $ProfileInfo.Status = 'Cancelled'
            Save-GlobalInfo
            return
          }
        }
      }

      # Second iteration: Backup of the policies that are going to change
      if (-not $script:BackupFolderPath) {
        Exit-WithError "[$ProfileName] No se ha definido la carpeta de la copia de seguridad." -Code -2
        return
      }
      try {
        Invoke-BackupPhase -ProfileName $ProfileName -ProfilePath $profilePath -Groups $ExecutableGroups -FolderPath $script:BackupFolderPath `
          -Metadata (New-BackupMetadata -Kind Set -ProfileName $ProfileName)
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Exit-WithError "[$ProfileName] No se ha podido crear la copia de seguridad: $_" -Code -2
        return
      }
      Remove-EmptyBackupFolder -FolderPath $script:BackupFolderPath
    }
    elseif ($isRestore) {
      # Plan: only the policies whose current value differs from the backup are copied and restored. A policy whose
      # check could not run is planned, so that the restore reports the problem
      foreach ($g in $ExecutableGroups) {
        try {
          Invoke-Group -ProfileName $ProfileName -ProfilePath $profilePath -GroupName $g.Name -GroupMeta $script:GroupMetaStore[$g.Name] -Manifest $g -Action "RestorePending"
        }
        catch {
          if (Test-WinEnsExit $_) { throw }
          Exit-WithError "[$ProfileName] Ha ocurrido un problema comprobando qué hay que restaurar en el grupo '$($g.Name)': $_"
        }
        $planned = [ordered]@{}
        $groupInfo = $script:GroupMetaStore[$g.Name].GroupInfo
        foreach ($name in $script:PolicyMetaStore[$g.Name].Keys) {
          $policyMeta = $script:PolicyMetaStore[$g.Name][$name]
          $policyInfo = $groupInfo.Policies | Where-Object { $_.Name -eq $name } | Select-Object -First 1
          if ((Get-PropertyValue $policyMeta 'RestorePending') -ne $false -and (Test-JustifiedPolicyException $policyMeta)) {
            # Justified exceptions of the organisation are not restored either
            if ($policyInfo) {
              $policyInfo.Status = 'Skipped'
              Set-PolicySkipReason -PolicyInfo $policyInfo -Reason 'Exception'
            }
            Show-Info "[$($g.Name)] [$name] Excepción justificada ($(Get-PropertyValue $policyMeta.Exception 'Justification')): no se restaurará."
          }
          elseif ((Get-PropertyValue $policyMeta 'RestorePending') -ne $false) {
            $planned[$name] = $true
            if ($policyInfo) { $policyInfo.Status = 'Pending' }
          }
          elseif ($policyInfo) {
            # Not restored: it already has the value of the backup, or the backup holds no value that can be restored
            $policyInfo.Status = if (Get-PropertyValue $policyMeta 'RestoreUnavailable') { 'Skipped' } else { 'Compliant' }
          }
        }
        $script:GroupMetaStore[$g.Name].Planned = $planned
        if ($planned.Count -eq 0) { $groupInfo.Status = 'Completed' }
      }
      Save-GlobalInfo
      if ((Get-PlannedPolicyCount -Groups $ExecutableGroups) -eq 0) {
        $unrestorable = @($script:Info.ManualActions | Where-Object { $_ }).Count
        if ($unrestorable -gt 0) {
          Show-Warning "[$ProfileName] No hay nada que se pueda restaurar automáticamente: $unrestorable política(s) no tienen el valor de la copia y requieren una acción manual."
        }
        else {
          Show-Success "[$ProfileName] El equipo ya tiene los valores de la copia: no hay nada que restaurar."
        }
      }

      # A copy taken before a restore holds hardened values: restoring it applies the profile again, so the same
      # remote access and virtual machine checks of a Set are needed. They are skipped only when the metadata proves
      # that the copy was taken when applying the profile; copies without valid metadata are checked too
      $sourceKind = $null
      try {
        $sourceMetadata = Read-BackupMetadata -FolderPath $script:BackupFolderPath
        $metadataKind = Get-PropertyValue $sourceMetadata 'Kind'
        if ($metadataKind) { $sourceKind = "$metadataKind" }
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Show-Warning "[$ProfileName] No se han podido leer los metadatos de la copia: $_"
      }
      if ($sourceKind -ne 'Set' -and (Resolve-AccessRiskPolicies -Groups $ExecutableGroups) -eq 'Cancel') {
        $ProfileInfo.Status = 'Cancelled'
        Save-GlobalInfo
        return
      }

      $ExecutableGroups = @($ExecutableGroups | Where-Object { $script:GroupMetaStore[$_.Name].Planned.Count -gt 0 })
      $script:Info.PlannedChanges = Get-PlannedPolicyCount -Groups $ExecutableGroups
      Save-GlobalInfo

      # Copy of the current state before restoring, so that the restore itself can be undone. Nothing is restored without it
      if ($ExecutableGroups.Count -gt 0) {
        # Current value -> value of the copy of each policy that is going to be restored, so that the operator sees
        # what will change before confirming it
        Show-RestoreChanges -ProfileName $ProfileName -Groups $ExecutableGroups | Out-Null
        # The policies of a domain, Microsoft Entra ID or an MDM can overwrite the restored values. Interactive
        # executions confirm the listed changes here (the restore was confirmed before knowing them)
        $managed = Resolve-ManagedComputerChange -ProfileName $ProfileName -ActionText 'restaurará la copia'
        if (-not $managed.Continue -or -not (Confirm-ProfileStep "Se van a restaurar $($script:Info.PlannedChanges) política(s) en este equipo$($managed.Text).")) {
          $ProfileInfo.Status = 'Cancelled'
          Save-GlobalInfo
          return
        }
        if (-not $script:PreRestoreFolderPath) {
          Exit-WithError "[$ProfileName] No se ha definido la carpeta para la copia del estado actual." -Code -2
          return
        }
        $errorsBefore = Get-ExecutionErrorCount
        try {
          Invoke-BackupPhase -ProfileName $ProfileName -ProfilePath $profilePath -Groups $ExecutableGroups -FolderPath $script:PreRestoreFolderPath `
            -Metadata (New-BackupMetadata -Kind PreRestore -ProfileName $ProfileName -SourceBackup (Split-Path -Path $script:BackupFolderPath -Leaf))
        }
        catch {
          if (Test-WinEnsExit $_) { throw }
          Exit-WithError "[$ProfileName] No se ha podido guardar una copia del estado actual, por lo que no se restaurará nada: $_" -Code -2
          return
        }
        if ((Get-ExecutionErrorCount) -gt $errorsBefore) {
          Exit-WithError "[$ProfileName] La copia del estado actual no se ha completado, por lo que no se restaurará nada." -Code -2
          return
        }
        Remove-EmptyBackupFolder -FolderPath $script:PreRestoreFolderPath
        Show-Info "[$ProfileName] Copia del estado actual guardada en '$(Split-Path -Path $script:PreRestoreFolderPath -Leaf)'."
      }
    }

    # The restart notice is saved before changing anything, so that it survives an interrupted execution. The previous
    # notice is kept, to put it back if a restore ends up changing nothing (every value already was the original one)
    $markerWritten = $false
    $previousMarker = $null
    if (($isSet -or $isRestore) -and $script:Info.PlannedChanges -gt 0 -and $script:PendingRestartPath) {
      try {
        if (Test-Path -LiteralPath $script:PendingRestartPath -PathType Leaf) {
          $previousMarker = [System.IO.File]::ReadAllText($script:PendingRestartPath)
        }
        $markerWritten = $true
        Set-PendingRestartMarker -Path $script:PendingRestartPath -ProfileName $ProfileName -Action $script:Info.Action
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Show-Warning "[$ProfileName] No se ha podido guardar el aviso de reinicio pendiente: $_" -NoConsole
      }
    }

    # Third iteration: Execute the action for each group
    foreach ($g in $ExecutableGroups) {
      $groupName = $g.Name
      try {
        Show-Info -Message "[$GroupName] Ejecutando la acción '$($script:Info.Action)'." -NoConsole
        Invoke-Group -ProfileName $ProfileName -ProfilePath $profilePath -GroupName $groupName -GroupMeta $script:GroupMetaStore[$groupName] -Manifest $g -Action $script:Info.Action
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        $script:GroupMetaStore[$groupName].GroupInfo.Status = 'Aborted'
        Save-GlobalInfo
        Exit-WithError "[$ProfileName] Ha ocurrido un problema ejecutando el grupo '$groupName': $_"
        continue
      }
      Show-Success -Message "[$GroupName] Grupo ejecutado." -NoConsole
      $script:GroupMetaStore[$groupName].GroupInfo.Status = 'Completed'
      Save-GlobalInfo
    }

    # Fourth to n iterations: Validate "Set" or "Restore" results
    if (($isSet -or $isRestore) -and $ExecutableGroups.Count -gt 0 -and (Get-PropertyValue $script:Config 'MaxValidationIterations') -gt 0) {
      Show-Header1Line "Validación de la acción"
      $loopCount = 0
      do {
        $loopCount++
        $script:AnyPolicyNotValidated = $false
        $script:SecpolLines = $null
        $script:AuditPolicyLines = $null
        foreach ($g in $ExecutableGroups) {
          $groupName = $g.Name
          try {
            Show-Info -Message "[$GroupName] Validando el grupo (iteración nº $loopCount)..."
            Invoke-Group -ProfileName $ProfileName -ProfilePath $profilePath -GroupName $groupName -GroupMeta $script:GroupMetaStore[$groupName] -Manifest $g -Action "Assert"
          }
          catch {
            if (Test-WinEnsExit $_) { throw }
            $script:GroupMetaStore[$groupName].GroupInfo.Status = 'Aborted'
            Save-GlobalInfo
            Exit-WithError "[$ProfileName] Ha ocurrido un problema validando el grupo '$groupName': $_"
            continue
          }
          Show-Success -Message "[$GroupName] Grupo validado." -NoConsole
          $script:GroupMetaStore[$groupName].GroupInfo.Status = 'Completed'
          Save-GlobalInfo
        }
      } while ($script:AnyPolicyNotValidated -and $loopCount -lt (Get-PropertyValue $script:Config 'MaxValidationIterations'))
      if ($script:AnyPolicyNotValidated) {
        # The last pass retried some policies, so it does not say whether that retry worked: a final pass only reads
        # them again, without retrying, and the result is based on it
        Show-Info -Message "[$ProfileName] Verificando el resultado del último reintento..."
        $script:SecpolLines = $null
        $script:AuditPolicyLines = $null
        foreach ($g in $ExecutableGroups) {
          $groupName = $g.Name
          try {
            Invoke-Group -ProfileName $ProfileName -ProfilePath $profilePath -GroupName $groupName -GroupMeta $script:GroupMetaStore[$groupName] -Manifest $g -Action "Verify"
          }
          catch {
            if (Test-WinEnsExit $_) { throw }
            $script:GroupMetaStore[$groupName].GroupInfo.Status = 'Aborted'
            Save-GlobalInfo
            Exit-WithError "[$ProfileName] Ha ocurrido un problema verificando el grupo '$groupName': $_"
            continue
          }
          $script:GroupMetaStore[$groupName].GroupInfo.Status = 'Completed'
          Save-GlobalInfo
        }

        $unverified = @(Get-UnverifiedPolicy -Groups $ExecutableGroups)
        if ($unverified.Count -gt 0) {
          $iterations = Get-PropertyValue $script:Config 'MaxValidationIterations'
          $names = ($unverified | ForEach-Object { "$($_.Group)/$($_.Name)" }) -join ', '
          $isSetAction = $script:Info.Action -eq "Set"
          $reason = if ($isSetAction) {
            "La política no tiene el valor esperado después de aplicarla y validarla $iterations vez/veces. Revisa si otra configuración (directiva de grupo, MDM, otro programa) la cambia y ajústala manualmente."
          }
          else {
            "La política no tiene el valor de la copia después de restaurarla y validarla $iterations vez/veces. Restáurala manualmente."
          }
          foreach ($policy in $unverified) {
            Add-ManualAction -GroupName $policy.Group -PolicyName $policy.Name -Reason $reason
          }
          $outcome = if ($isSetAction) { 'no se han ajustado' } else { 'no se han restaurado' }
          Exit-WithError -Message "[$ProfileName] Se ha alcanzado el número máximo de iteraciones de validación y $($unverified.Count) política(s) $outcome`: $names."
          # When errors are not fatal, the profile is still completed: the error is reported at the end (exit code 3)
        }
        else {
          Show-Success "[$ProfileName] El último reintento ha funcionado: todas las políticas tienen el valor esperado." -NoConsole
        }
      }
    }

    if ($isRestore -and $markerWritten -and $script:Info.AppliedChanges -eq 0) {
      try {
        if ($null -ne $previousMarker) {
          [System.IO.File]::WriteAllText($script:PendingRestartPath, $previousMarker, [System.Text.UTF8Encoding]::new($false))
        }
        else {
          Remove-Item -LiteralPath $script:PendingRestartPath -Force -ErrorAction Stop
        }
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Show-Warning "[$ProfileName] No se ha podido retirar el aviso de reinicio pendiente: $_" -NoConsole
      }
    }
  }

  # Save the profile status as completed ('CompletedWithErrors' when non-fatal errors were recorded) and its summary
  Complete-ProfileInfo -ProfileInfo $ProfileInfo
}

# Function to execute a group within a profile
function Invoke-Group {
  param (
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter(Mandatory = $true)]
    [string]$ProfilePath,
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$GroupMeta,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$Manifest,
    # Verify: final read-only check of the planned policies after the last validation pass, without retrying (the
    # policies run their Initialize action, and also RestorePending when restoring)
    [Parameter(Mandatory = $true)]
    [ValidateSet('Initialize', 'Test', 'Backup', 'Set', 'Restore', 'Assert', 'RestorePending', 'Verify')]
    [string]$Action
  )

  if (-not $GroupMeta.Initialized -and $Action -ne "Initialize") {
    Show-Warning -Message "[$GroupName] El grupo no ha sido inicializado, por lo que no se ejecutará la acción." -NoConsole
    $GroupMeta.GroupInfo.Status = 'Aborted'
    Save-GlobalInfo
    return
  }

  # Checking what a restore would change is part of the planning: it does not change the status of the group
  if ($Action -ne "RestorePending") {
    $GroupMeta.GroupInfo.Status = $Action
    Save-GlobalInfo
  }

  switch ($Action) {
    "Initialize" {
      # The group exists in the shared catalog or among the profile's own policies
      if (-not (Test-SafeName $GroupName) -or -not (Test-PolicyGroup -ProfileName $ProfileName -GroupName $GroupName -ProfilePath $ProfilePath)) {
        if ($script:Info.Action -eq "Restore") {
          # The group is in the backup but no longer in the profile: report its policies instead of ignoring them
          $backupPolicies = Get-PropertyValue $Manifest 'Policies'
          foreach ($policyName in @($backupPolicies)) {
            if ($null -eq $policyName) { continue }
            Add-ManualAction -GroupName $GroupName -PolicyName "$policyName" -Reason "El grupo ya no existe ni en el perfil ni en el catálogo de políticas, por lo que la política no se puede restaurar."
          }
          Show-Warning "[$GroupName] El grupo ya no existe ni en el perfil ni en el catálogo de políticas, por lo que sus políticas no se pueden restaurar."
          $GroupMeta.GroupInfo.Status = 'Skipped'
          $GroupMeta.ShouldExecute = $false
          Save-GlobalInfo
          return
        }
        Exit-WithError "[$GroupName] El grupo no existe ni en el perfil ni en el catálogo de políticas."
        return
      }

      $GroupMeta.ShouldExecute = $true
      if (-not (Test-HasProperty $GroupMeta 'SkippedPolicies') -or $null -eq $GroupMeta.SkippedPolicies) {
        $GroupMeta | Add-Member -NotePropertyName SkippedPolicies -NotePropertyValue ([ordered]@{}) -Force
      }
      # Get-PropertyValue returns an array as one object: it is assigned first, then enumerated
      $manifestPolicies = Get-PropertyValue $Manifest 'Policies'
      $manifestPolicyNames = @(@($manifestPolicies) | Where-Object { $null -ne $_ } | ForEach-Object { "$_" })

      # Check if group is enabled. A restore does not depend on the current configuration. A group missing from the
      # configuration (for example, added by an update of the tool) is reported, and the run ends with exit code 2
      if ($script:Info.Action -ne "Restore") {
        $groupState = Get-ScriptsEnabledState -ProfileName $ProfileName -GroupName $GroupName
        if ($groupState -ne 'Enabled') {
          $GroupMeta.GroupInfo.Status = 'Skipped'
          $GroupMeta.GroupInfo | Add-Member -NotePropertyName SkipReason -NotePropertyValue $groupState -Force
          $GroupMeta.ShouldExecute = $false
          Write-Host ""
          if ($groupState -eq 'NotConfigured') {
            foreach ($policyName in $manifestPolicyNames) { Add-NotConfiguredPolicy -GroupName $GroupName -PolicyName $policyName }
            Show-Warning -Message "[$GroupName] Grupo nuevo, no incluido en la configuración: no se ejecutará. Añádelo desde 'Ver configuración'."
          }
          else {
            # Disabled on purpose by the organisation (false): only logged
            Show-Info -Message "[$GroupName] Grupo deshabilitado en la configuración. No se ejecutará." -NoConsole
          }
          foreach ($policyName in $manifestPolicyNames) {
            Add-SkippedPolicyMetadata -ProfileName $ProfileName -ProfilePath $ProfilePath -GroupName $GroupName -GroupMeta $GroupMeta -PolicyName $policyName
          }
          Save-GlobalInfo
          return
        }
      }

      # Build the policy file list in the order defined by the manifest
      $policyScripts = New-Object System.Collections.Generic.List[object]
      foreach ($p in $manifestPolicyNames) {
        # The profile's own file, or the one of the shared catalog ($null if neither exists)
        $resolved = if (Test-SafeName "$p") { Resolve-PolicyScript -ProfileName $ProfileName -GroupName $GroupName -PolicyName "$p" -ProfilePath $ProfilePath } else { $null }
        $policyScripts.Add([PSCustomObject]@{ BaseName = $p; FullName = $(if ($resolved) { $resolved.Path } else { $null }) })
      }

      if ($script:Info.Action -eq "Set" -or ($script:Info.Action -eq "Test" -and (Get-PropertyValue $script:Config 'TestOnlyEnabled'))) {
        # Check if all policies in the group are disabled
        $policyStates = [ordered]@{}
        foreach ($policyScript in $policyScripts) {
          $policyStates["$($policyScript.BaseName)"] = Get-ScriptsEnabledState -ProfileName $ProfileName -GroupName $GroupName -PolicyName "$($policyScript.BaseName)"
        }
        if (@($policyStates.Values | Where-Object { $_ -eq 'Enabled' }).Count -eq 0) {
          $GroupMeta.GroupInfo.Status = 'Skipped'
          $GroupMeta.GroupInfo | Add-Member -NotePropertyName SkipReason -NotePropertyValue 'NoEnabledPolicies' -Force
          $GroupMeta.ShouldExecute = $false
          Show-Info -Message "[$GroupName] No se encontraron políticas habilitadas en el grupo."
          $notConfiguredPolicies = @($policyStates.Keys | Where-Object { $policyStates[$_] -eq 'NotConfigured' })
          foreach ($policyName in $notConfiguredPolicies) { Add-NotConfiguredPolicy -GroupName $GroupName -PolicyName $policyName }
          if ($notConfiguredPolicies.Count -gt 0) {
            Show-Warning -Message "[$GroupName] $($notConfiguredPolicies.Count) política(s) nuevas, no incluidas en la configuración, no se ejecutarán ($($notConfiguredPolicies -join ', ')). Añádelas desde 'Ver configuración'."
          }
          foreach ($policyName in @($policyStates.Keys)) {
            Add-SkippedPolicyMetadata -ProfileName $ProfileName -ProfilePath $ProfilePath -GroupName $GroupName -GroupMeta $GroupMeta -PolicyName $policyName
          }
          Save-GlobalInfo
          return
        }
      }

      # Backup file and object for this group's policies
      $GroupMeta.BackupFilePath = if ($script:BackupFolderPath) { Join-Path $script:BackupFolderPath "$GroupName.json" } else { $null }
      $GroupMeta.Backup = [ordered]@{}

      if ($script:Info.Action -eq "Restore") {
        # Copy of the current state taken before restoring
        $GroupMeta.PreRestoreFilePath = if ($script:PreRestoreFolderPath) { Join-Path $script:PreRestoreFolderPath "$GroupName.json" } else { $null }
        $GroupMeta.PreRestoreBackup = [ordered]@{}

        # Load the backup file if it exists
        if ($GroupMeta.BackupFilePath -and (Test-Path -LiteralPath $GroupMeta.BackupFilePath)) {
          $loadedBackup = ConvertTo-HashtableRecursive (Get-Content -LiteralPath $GroupMeta.BackupFilePath -Raw -Encoding UTF8 | ConvertFrom-Json)
          if ($loadedBackup -isnot [System.Collections.IDictionary]) {
            throw "El archivo de respaldo del grupo no tiene un formato válido."
          }
          $GroupMeta.Backup = $loadedBackup
        }
        else {
          Show-Info -Message "[$GroupName] Omitiendo por no existir archivo de respaldo." -NoConsole
          $GroupMeta.GroupInfo.Status = 'Skipped'
          Save-GlobalInfo
          $GroupMeta.ShouldExecute = $false
          return
        }
      }

      # Read each policy file and store its metadata object inside $script:PolicyMetaStore
      $script:PolicyMetaStore[$GroupName] = [ordered]@{}
      # Virtualization platform, checked once and only if a policy needs it (automatic exceptions of virtual machines)
      $virtualizationPlatform = $null
      $virtualizationChecked = $false
      foreach ($policyScript in $policyScripts) {
        $PolicyInfo = $null
        try {
          # Object with policy's execution information
          $PolicyInfo = [PSCustomObject]@{
            Name       = $policyScript.BaseName
            Status     = 'Pending'
            # Why the policy was not executed (Set-PolicySkipReason), or $null
            SkipReason = $null
          }

          $GroupMeta.GroupInfo.Policies += $PolicyInfo
          $PolicyInfo.Status = 'Loading'
          Save-GlobalInfo

          # Skip if the policy is not enabled in the configuration or if the backup does not contain the policy. A
          # policy missing from the configuration (new) is reported, and the run ends with exit code 2
          $policyState = if ($script:Info.Action -eq "Set" -or ($script:Info.Action -eq "Test" -and (Get-PropertyValue $script:Config 'TestOnlyEnabled'))) {
            Get-ScriptsEnabledState -ProfileName $ProfileName -GroupName $GroupName -PolicyName $PolicyInfo.Name
          }
          else { 'Enabled' }
          if ($policyState -ne 'Enabled') {
            $PolicyInfo.Status = 'Skipped'
            Set-PolicySkipReason -PolicyInfo $PolicyInfo -Reason $policyState
            if ($policyState -eq 'NotConfigured') {
              Add-NotConfiguredPolicy -GroupName $GroupName -PolicyName $PolicyInfo.Name
              Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] Política nueva, no incluida en la configuración: no se ejecutará. Añádela desde 'Ver configuración'."
            }
            else {
              Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Política no habilitada en la configuración."
            }
            Add-SkippedPolicyMetadata -ProfileName $ProfileName -ProfilePath $ProfilePath -GroupName $GroupName -GroupMeta $GroupMeta -PolicyName $PolicyInfo.Name
            Save-GlobalInfo
            continue
          }
          elseif ($script:Info.Action -eq "Restore" -and -not $GroupMeta.Backup.Contains($PolicyInfo.Name)) {
            $PolicyInfo.Status = 'Skipped'
            Set-PolicySkipReason -PolicyInfo $PolicyInfo -Reason 'NotInBackup'
            Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Política no encontrada en el archivo de respaldo. No se restaurará."
            Save-GlobalInfo
            continue
          }
          elseif ($script:Info.Action -eq "Restore" -and (-not (Test-SafeName $PolicyInfo.Name) -or -not $policyScript.FullName)) {
            # The policy is in the backup but its file no longer exists: it cannot be restored, and must not be ignored silently
            $PolicyInfo.Status = 'Skipped'
            Set-PolicySkipReason -PolicyInfo $PolicyInfo -Reason 'Missing'
            Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason "La política ya no existe ni en el perfil ni en el catálogo de políticas, por lo que no se puede restaurar."
            Show-Warning "[$GroupName] [$($PolicyInfo.Name)] La política ya no existe ni en el perfil ni en el catálogo de políticas, por lo que no se puede restaurar."
            continue
          }
          elseif (-not $policyScript.FullName) {
            Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No se ha encontrado el archivo de la política ni en el perfil ni en el catálogo de políticas."
            continue
          }

          # Read the metadata object of the policy (.psd1 data file, or $PolicyMeta of a .ps1 script). The functions of
          # a Custom policy are loaded when it is executed
          $PolicyMeta = Import-PolicyDefinition -Path $policyScript.FullName -Config $script:Config

          # Validate the policy metadata
          Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Validando la estructura del objeto de metadatos de la política..." -NoConsole
          $policyType = Get-PropertyValue $PolicyMeta 'Type'
          if (-not $PolicyMeta) {
            Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] El objeto de metadatos de la política no está definido."
            continue
          }
          elseif (-not ($PolicyInfo.Name -eq (Get-PropertyValue $PolicyMeta 'Name'))) {
            Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] El nombre de la política en el objeto de metadatos no coincide con el nombre del archivo."
            continue
          }
          elseif (-not $policyType) {
            Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] El objeto de metadatos no tiene una clave 'Type' definida."
            continue
          }
          else {
            # Dynamically construct the template variable name based on the type of the policy
            $dynamicTemplateName = "$($policyType)PolicyMetaTemplate"

            # Retrieve the template variable. The types added in 3.0.0 have their required fields checked by
            # Test-PolicyDefinitionSchema, so for them the template is optional
            $hasTemplate = [bool](Get-Variable -Name $dynamicTemplateName -ErrorAction SilentlyContinue)
            $schemaCheckedType = "$policyType" -in @('FileSecurity', 'WindowsComponent', 'AuditSubcategory')
            if (-not $hasTemplate -and -not $schemaCheckedType) {
              Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No se encontró la plantilla de metadatos para el tipo de política '$policyType'."
              continue
            }

            $TypePolicyMetaTemplate = if ($hasTemplate) { (Get-Variable -Name $dynamicTemplateName -ErrorAction Stop).Value } else { $null }

            if ($hasTemplate -and -not (Test-ObjectStructure -Template $TypePolicyMetaTemplate -Target $PolicyMeta -AllowAdditionalProperties)) {
              Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] La estructura del objeto de metadatos de la política no es válida, para más información, consulta los registros."
              continue
            }

            # Closed sets of values (type, comparison method of the type, registry value type, security area,
            # AccessRisk, AppliesTo...): a policy that is not well defined fails here, not in the middle of the run.
            # The list is assigned before @(), because the function returns it as one object
            $schemaProblemList = Test-PolicyDefinitionSchema -PolicyMeta $PolicyMeta
            $schemaProblems = @($schemaProblemList)
            if ($schemaProblems.Count -gt 0) {
              Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] La definición de la política no es válida: $($schemaProblems -join ' ')"
              continue
            }
          }

          # Runtime properties of every policy (Exception, NotApplicable, RequiresRestart, PendingReboot), then the
          # exception the organisation declares for it (PolicyExceptions), or the automatic one of a virtual machine
          Add-PolicyRuntimeProperty -PolicyMeta $PolicyMeta
          if (-not $virtualizationChecked -and "$(Get-PropertyValue $PolicyMeta 'AccessRisk')" -eq 'VirtualMachine' -and
            (Get-PropertyValue $script:Config 'VirtualMachineExceptions') -ne $false) {
            $virtualizationChecked = $true
            try {
              $virtualizationPlatform = Get-VirtualizationPlatform
            }
            catch {
              if (Test-WinEnsExit $_) { throw }
              Show-Warning "[$GroupName] No se ha podido comprobar si el equipo es una máquina virtual: $_" -NoConsole
            }
          }
          Resolve-PolicyException -ProfileName $ProfileName -PolicyMeta $PolicyMeta -Config $script:Config -VirtualizationPlatform $virtualizationPlatform

          # Initialize properties if they don't exist
          if ($null -eq (Get-PropertyValue $PolicyMeta 'Initialized')) {
            $PolicyMeta | Add-Member -NotePropertyName Initialized -NotePropertyValue $false -Force
          }
          if ($null -eq (Get-PropertyValue $PolicyMeta 'IsValid')) {
            $PolicyMeta | Add-Member -NotePropertyName IsValid -NotePropertyValue $false -Force
          }
          if ($null -eq (Get-PropertyValue $PolicyMeta 'CurrentValue')) {
            $PolicyMeta | Add-Member -NotePropertyName CurrentValue -NotePropertyValue $null -Force
          }

          # Look for policy-specific invoke function
          $invokeFunction = "Invoke-$($policyType)Policy"
          if (-not (Get-Command -Name $invokeFunction -ErrorAction SilentlyContinue)) {
            Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Tipo de política '$policyType' no soportado."
            continue
          }

          $script:PolicyMetaStore[$GroupName][$PolicyInfo.Name] = $PolicyMeta
          $PolicyMeta = $null

          $PolicyInfo.Status = 'Loaded'
          Save-GlobalInfo
        }
        catch {
          if (Test-WinEnsExit $_) { throw }
          $failedName = if ($PolicyInfo) { $PolicyInfo.Name } else { "$($policyScript.BaseName)" }
          if ($PolicyInfo) { $PolicyInfo.Status = 'Aborted' }
          Save-GlobalInfo
          Exit-WithError "[$GroupName] Ha ocurrido un problema cargando la política '$failedName': $_"
          continue
        }
      }
      $GroupMeta.Initialized = $true
      # Nothing else to do for this action: the policies are initialized by the loop below
    }
  }

  try {
    switch ($Action) {
      "Test" {
        Show-Header1Line $GroupName.Replace('_', '.').ToLower()
        Show-TableHeader
      }
      "Backup" {
        # When restoring, the backup is a copy of the current state taken before restoring
        $backupTargetPath = if ($script:Info.Action -eq "Restore") { $GroupMeta.PreRestoreFilePath } else { $GroupMeta.BackupFilePath }
        $activeBackup = if ($script:Info.Action -eq "Restore") { $GroupMeta.PreRestoreBackup } else { $GroupMeta.Backup }

        # Create the backup file. The properties of the group are only filled once the file has been created, so that
        # the cleanup below never removes a file that this execution did not create
        $backupStream = $null
        $backupWriter = $null
        try {
          $backupStream = [System.IO.File]::Open($backupTargetPath, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::Read)
          $backupWriter = [System.IO.StreamWriter]::new($backupStream, [System.Text.Encoding]::UTF8)
          $backupWriter.AutoFlush = $true
        }
        catch {
          if (Test-WinEnsExit $_) { throw }
          if ($backupWriter) { try { $backupWriter.Dispose() } catch { Write-Verbose "No se ha podido cerrar el archivo de respaldo: $_" } }
          if ($backupStream) { try { $backupStream.Close() } catch { Write-Verbose "No se ha podido cerrar el archivo de respaldo: $_" } }
          Exit-WithError -Message "[$GroupName] No se ha podido crear el archivo de respaldo: $backupTargetPath. $_" -Code -2
          return
        }
        # Add-Member also covers a group object created without these properties
        $GroupMeta | Add-Member -NotePropertyName ActiveBackup -NotePropertyValue $activeBackup -Force
        $GroupMeta | Add-Member -NotePropertyName ActiveBackupPath -NotePropertyValue $backupTargetPath -Force
        $GroupMeta | Add-Member -NotePropertyName BackupStream -NotePropertyValue $backupStream -Force
        $GroupMeta | Add-Member -NotePropertyName BackupWriter -NotePropertyValue $backupWriter -Force
        # Initialize the backup file with the current content (an empty JSON object)
        Save-Backup -GroupName $GroupName
      }
      "Set" {
        Show-Header1Line $GroupName.Replace('_', '.').ToLower()
      }
      "Restore" {
        Show-Header1Line $GroupName.Replace('_', '.').ToLower()
      }
    }

    $groupPolicies = $script:PolicyMetaStore[$GroupName]
    $policyNames = if ($groupPolicies) { @($groupPolicies.Keys) } else { @() }

    # Reset all policies' status
    foreach ($p in $policyNames) {
      $PolicyInfo = $GroupMeta.GroupInfo.Policies | Where-Object { $_.Name -eq $p } | Select-Object -First 1
      if ($PolicyInfo) { $PolicyInfo.Status = 'Pending' }
    }
    Save-GlobalInfo

    # Perform the action for each policy
    foreach ($p in $policyNames) {
      $PolicyInfo = $null
      try {
        $PolicyInfo = $GroupMeta.GroupInfo.Policies | Where-Object { $_.Name -eq $p } | Select-Object -First 1
        if (-not $PolicyInfo) { continue }

        # Only the planned policies are shown, backed up, changed and validated
        if ($null -ne $GroupMeta.Planned -and $Action -in @("Test", "Backup", "Set", "Restore", "Assert", "Verify") -and -not $GroupMeta.Planned.Contains($PolicyInfo.Name)) {
          if ($Action -ne "Test") {
            $skippedMeta = $groupPolicies[$PolicyInfo.Name]
            # When restoring, a policy that is not planned already has the value of the backup, unless the backup holds
            # no value that can be restored
            $PolicyInfo.Status = if ($script:Info.Action -eq "Restore") {
              if ((Get-PropertyValue $skippedMeta 'RestorePending') -eq $false -and -not (Get-PropertyValue $skippedMeta 'RestoreUnavailable')) { 'Compliant' } else { 'Skipped' }
            }
            elseif (Get-PropertyValue $skippedMeta 'IsValid') { 'Compliant' } else { 'Skipped' }
          }
          continue
        }

        # A policy that was not backed up was not changed either: there is nothing to verify
        if ($Action -eq "Verify" -and -not $GroupMeta.Backup.Contains($PolicyInfo.Name)) { continue }

        if (($Action -eq "Set" -or $Action -eq "Assert") -and -not $GroupMeta.Backup.Contains($PolicyInfo.Name)) {
          $PolicyInfo.Status = 'Skipped'
          Set-PolicySkipReason -PolicyInfo $PolicyInfo -Reason 'NotInBackup'
          Save-GlobalInfo
          Show-Warning "[$GroupName] [$($PolicyInfo.Name)] No se ha encontrado una copia de respaldo para esta política, por lo que no se ajustará."
          continue
        }

        $PolicyInfo.Status = 'Running'
        Save-GlobalInfo
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Ejecutando acción '$Action'..." -NoConsole

        # Actions of the policy: Verify only reads the current value again (and compares it with the backup when restoring)
        $policyActions = if ($Action -eq "Verify") {
          if ($script:Info.Action -eq "Restore") { @("Initialize", "RestorePending") } else { @("Initialize") }
        }
        else { @($Action) }
        $policyBackup = if ($Action -eq "Backup" -and $script:Info.Action -eq "Restore") { $GroupMeta.PreRestoreBackup } else { $GroupMeta.Backup }
        foreach ($policyAction in $policyActions) {
          $PolicyMeta = $groupPolicies[$PolicyInfo.Name]
          if ($PolicyMeta.Type -eq "Custom") {
            # Load custom functions, from the same script that defined the policy (the profile's own or the catalog's).
            # They are defined in this scope, so that Invoke-CustomPolicy finds them. Invoke-CustomPolicy removes them
            # after each action, so they are loaded again for every action
            $scriptPath = (Resolve-PolicyScript -ProfileName $ProfileName -GroupName $GroupName -PolicyName $PolicyInfo.Name -ProfilePath $ProfilePath).Path
            . $scriptPath
            # The script also defines its own $PolicyMeta: the stored object is the one used
            $PolicyMeta = $groupPolicies[$PolicyInfo.Name]
          }

          $invokeFunction = "Invoke-$($PolicyMeta.Type)Policy"
          & $invokeFunction -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $policyBackup -Action $policyAction
        }

        $PolicyInfo.Status = 'Completed'
        Save-GlobalInfo
        Show-Success "[$GroupName] [$($PolicyInfo.Name)] Política ejecutada." -NoConsole
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        $failedName = if ($PolicyInfo) { $PolicyInfo.Name } else { "$p" }
        if ($PolicyInfo) { $PolicyInfo.Status = 'Aborted' }
        Save-GlobalInfo
        Exit-WithError "[$GroupName] Ha ocurrido un problema ejecutando la política '$failedName': $_"
        continue
      }
    }
  }
  finally {
    if ($Action -eq "Backup") {
      Close-GroupBackupFile -GroupMeta $GroupMeta
    }
  }
}

# Closes the backup file opened by the Backup action of a group, removes it if the backup holds no policy (only when
# this execution created it) and clears the properties of the group. It runs in a 'finally' block, also while the end
# of the execution unwinds (when the log is already closed), so it never logs nor throws
function Close-GroupBackupFile {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$GroupMeta
  )

  $stream = Get-PropertyValue $GroupMeta 'BackupStream'
  $writer = Get-PropertyValue $GroupMeta 'BackupWriter'
  $path = Get-PropertyValue $GroupMeta 'ActiveBackupPath'
  $activeBackup = Get-PropertyValue $GroupMeta 'ActiveBackup'

  if ($null -ne $writer) {
    try { $writer.Dispose() } catch { Write-Verbose "No se ha podido cerrar el archivo de respaldo '$path': $_" }
  }
  if ($null -ne $stream) {
    try { $stream.Close() } catch { Write-Verbose "No se ha podido cerrar el archivo de respaldo '$path': $_" }
    # If the backup is empty, remove the file
    if ($path -and ($null -eq $activeBackup -or $activeBackup.Count -eq 0)) {
      try { Remove-Item -LiteralPath $path -Force -ErrorAction Stop } catch { Write-Verbose "No se ha podido eliminar el archivo de respaldo vacío '$path': $_" }
    }
  }

  foreach ($name in @('ActiveBackup', 'ActiveBackupPath', 'BackupStream', 'BackupWriter')) {
    if (Test-HasProperty $GroupMeta $name) {
      $GroupMeta.$name = $null
    }
    else {
      $GroupMeta | Add-Member -NotePropertyName $name -NotePropertyValue $null -Force
    }
  }
}
