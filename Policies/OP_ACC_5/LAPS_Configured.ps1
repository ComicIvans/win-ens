###############################################################################
# LAPS_Configured.ps1
# Windows LAPS: copia de seguridad de la contraseña del administrador local
###############################################################################
# Check only: the tool never configures Windows LAPS, which needs Active Directory or Microsoft Entra ID (AppliesTo
# 'DomainOrEntraMember': on a computer joined to neither, the engine reports the policy as without effect).
# Windows LAPS reads its settings from the first of these registry roots that holds at least one value: the LAPS CSP
# (MDM/Intune), the LAPS group policy and the local configuration. BackupDirectory = 1 (Microsoft Entra ID) or 2
# (Active Directory) means that the password is managed and backed up; 0 or no value means that LAPS is disabled.
# Legacy Microsoft LAPS (AdmPwdEnabled = 1 under its own policy key) is reported as compliant too, with a note.

[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name                 = 'LAPS_Configured'
  Description          = 'Windows LAPS: copia de seguridad de la contraseña del administrador local configurada'
  Type                 = 'Custom'
  EnsMeasure           = 'op.acc.6'
  AppliesTo            = 'DomainOrEntraMember'
  Reference            = 'Microsoft: Configure policy settings for Windows LAPS'
  Source               = 'Extensión'
  IsValid              = $null
  CurrentValue         = $null
  PolicyRoot           = $null   # Name of the active policy root (CSP, directiva de grupo, configuración local, LAPS heredado)
  BackupDirectory      = $null
  RequiresManualAction = $false
  ManualActionOnly     = $false
  ManualActionReason   = $null
}

# Policy roots of Windows LAPS, in the order Windows reads them
function Get-LapsPolicyRoot {
  return @(
    [PSCustomObject]@{ Name = 'CSP (MDM)'; Path = 'HKLM:\SOFTWARE\Microsoft\Policies\LAPS' }
    [PSCustomObject]@{ Name = 'directiva de grupo'; Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\LAPS' }
    [PSCustomObject]@{ Name = 'configuración local'; Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\LAPS\Config' }
  )
}

# Values of a registry key as a hashtable (name -> value), or $null when the key does not exist. It never throws
function Get-LapsRegistryValues {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path
  )
  if (-not (Test-Path -LiteralPath $Path)) { return $null }
  $values = @{}
  $item = Get-ItemProperty -LiteralPath $Path -ErrorAction SilentlyContinue
  if ($null -eq $item) { return $values }
  foreach ($property in $item.PSObject.Properties) {
    # Members added by the registry provider, not values of the key
    if ($property.Name -in @('PSPath', 'PSParentPath', 'PSChildName', 'PSDrive', 'PSProvider')) { continue }
    $values[$property.Name] = $property.Value
  }
  return $values
}

function Initialize-Policy {
  $PolicyMeta.PolicyRoot = $null
  $PolicyMeta.BackupDirectory = $null
  $legacy = $false
  foreach ($root in @(Get-LapsPolicyRoot)) {
    $values = Get-LapsRegistryValues -Path $root.Path
    if ($null -eq $values -or $values.Count -eq 0) { continue }
    $PolicyMeta.PolicyRoot = $root.Name
    # Settings that are not defined in the active root take their default value: BackupDirectory 0 (disabled)
    $directory = ConvertTo-PolicyNumber $values['BackupDirectory']
    $PolicyMeta.BackupDirectory = if ($null -ne $directory) { $directory } else { 0 }
    break
  }
  if (-not $PolicyMeta.PolicyRoot) {
    $legacyValues = Get-LapsRegistryValues -Path 'HKLM:\SOFTWARE\Policies\Microsoft Services\AdmPwd'
    if ($null -ne $legacyValues -and "$($legacyValues['AdmPwdEnabled'])" -eq '1') {
      $legacy = $true
      $PolicyMeta.PolicyRoot = 'LAPS heredado (AdmPwd)'
    }
  }

  $PolicyMeta.IsValid = $legacy -or ($PolicyMeta.BackupDirectory -eq 1 -or $PolicyMeta.BackupDirectory -eq 2)
  $PolicyMeta.CurrentValue = if ($legacy) {
    'LAPS heredado de Microsoft activado (AdmPwdEnabled = 1); conviene migrar a Windows LAPS'
  }
  elseif (-not $PolicyMeta.PolicyRoot) {
    'Windows LAPS no está configurado'
  }
  else {
    $directoryText = switch ("$($PolicyMeta.BackupDirectory)") {
      '0' { 'desactivado (0)' }
      '1' { 'Microsoft Entra ID (1)' }
      '2' { 'Active Directory (2)' }
      Default { "valor no válido ($($PolicyMeta.BackupDirectory))" }
    }
    "BackupDirectory = $directoryText, según $($PolicyMeta.PolicyRoot)"
  }

  # The tool never configures LAPS. On a standalone computer (NotApplicable) there is nothing to report
  $notApplicable = Get-PropertyValue $PolicyMeta 'NotApplicable'
  $manual = -not $PolicyMeta.IsValid -and -not $notApplicable
  $PolicyMeta.RequiresManualAction = $manual
  $PolicyMeta.ManualActionOnly = $manual
  $PolicyMeta.ManualActionReason = if ($manual) {
    'Configura Windows LAPS desde la directiva de grupo (Configuración del equipo > Plantillas administrativas > Sistema > LAPS) o desde Intune, con BackupDirectory = 2 (Active Directory) o 1 (Microsoft Entra ID).'
  }
  else { $null }
}

function Test-Policy {
  Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue 'BackupDirectory = 1 (Microsoft Entra ID) o 2 (Active Directory)' -CurrentValue $PolicyMeta.CurrentValue -ValidValue:$PolicyMeta.IsValid -PolicyMeta $PolicyMeta
}

function Backup-Policy {
  # Informative only: LAPS is never changed
  $Backup[$PolicyInfo.Name] = [PSCustomObject]@{ PolicyRoot = $PolicyMeta.PolicyRoot; BackupDirectory = $PolicyMeta.BackupDirectory }
  Save-Backup -GroupName $GroupName -PolicyName $PolicyInfo.Name
}

function Set-Policy {
  # Nothing is configured: the pending action is reported at the end of the execution
}

function Restore-Policy {
  Show-Warning "[$($PolicyInfo.Name)] Esta política no se modifica automáticamente, por lo que no hay nada que restaurar."
}

function Assert-Policy {
  switch ($script:Info.Action) {
    "Set" {
      Initialize-Policy
      return [bool]$PolicyMeta.IsValid
    }
  }
  return $true
}
