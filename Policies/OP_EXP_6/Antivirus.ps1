###############################################################################
# Antivirus.ps1
# Antivirus
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name                 = 'Antivirus'
  Description          = 'Antivirus'
  Type                 = 'Custom'
  EnsMeasure           = 'op.exp.6'
  # Maximum age of the Microsoft Defender signatures. 7 days is the default of Defender itself ("number of days before
  # virus definitions are considered out of date"); computers without Internet access need another update channel
  MaxSignatureAgeDays  = 7
  IsValid              = $null
  Defender             = $null
  OtherAv              = $null
  RequiresManualAction = $false
  ManualActionOnly     = $false
  ManualActionReason   = $null
}

# Reads what may explain why Microsoft Defender is not fully on: state of the WinDefend service and the group policy
# that turns it off. Returns a list of texts (empty if nothing was found)
function Get-AntivirusDiagnosis {
  $notes = New-Object System.Collections.Generic.List[string]
  $service = Get-Service -Name 'WinDefend' -ErrorAction SilentlyContinue
  if ($null -eq $service) { $notes.Add("el servicio WinDefend no existe") }
  elseif ("$($service.Status)" -ne 'Running') { $notes.Add("el servicio WinDefend está '$($service.Status)'") }
  $policyKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender'
  if (Test-Path -LiteralPath $policyKey) {
    $policy = Get-ItemProperty -LiteralPath $policyKey -ErrorAction SilentlyContinue
    if ("$(Get-PropertyValue $policy 'DisableAntiSpyware')" -eq '1') {
      $notes.Add("una directiva de grupo lo desactiva (DisableAntiSpyware = 1 en $policyKey)")
    }
  }
  return $notes.ToArray()
}

function Initialize-Policy {
  # Antivirus products registered in the Security Center. In productState (undocumented by Microsoft, used by every
  # known inventory tool), bit 0x1000 means "enabled" and a low byte of 0x00 means "signatures up to date" (0x10: out
  # of date). These are heuristics: they must be checked on a computer with the product installed
  $products = @()
  try {
    $products = @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntivirusProduct -ErrorAction Stop)
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Show-Warning "[$($PolicyInfo.Name)] No se han podido consultar los antivirus registrados en el Centro de seguridad: $_" -NoConsole
  }
  $PolicyMeta.OtherAv = @(
    $products | Where-Object { $null -ne $_ -and "$($_.displayName)" -notmatch '^(Windows|Microsoft) Defender' } | ForEach-Object {
      [PSCustomObject]@{
        Name                = "$($_.displayName)"
        ProductState        = $_.productState
        Enabled             = [bool]([int64]$_.productState -band 0x1000)
        SignaturesUpToDate  = (([int64]$_.productState -band 0xFF) -eq 0x00)
      }
    }
  )

  # Microsoft Defender status. If it cannot be read (not installed, disabled by another antivirus...), it is not enabled.
  # Values that a version may not report are kept as $null and not required
  $PolicyMeta.Defender = $null
  try {
    $status = Get-MpComputerStatus -ErrorAction Stop
    $outOfDate = Get-PropertyValue $status 'DefenderSignaturesOutOfDate'
    $signatureAge = ConvertTo-PolicyNumber (Get-PropertyValue $status 'AntivirusSignatureAge')
    $runningMode = Get-PropertyValue $status 'AMRunningMode'
    $tamper = Get-PropertyValue $status 'IsTamperProtected'
    $PolicyMeta.Defender = [PSCustomObject]@{
      AMServiceEnabled            = [bool]$status.AMServiceEnabled
      AntivirusEnabled            = [bool]$status.AntivirusEnabled
      AntispywareEnabled          = [bool]$status.AntispywareEnabled
      RealTimeProtectionEnabled   = [bool]$status.RealTimeProtectionEnabled
      DefenderSignaturesOutOfDate = $(if ($null -ne $outOfDate) { [bool]$outOfDate } else { $null })
      AntivirusSignatureAge       = $signatureAge
      AMRunningMode               = $(if ($null -ne $runningMode -and "$runningMode" -ne '') { "$runningMode" } else { $null })
      IsTamperProtected           = $(if ($null -ne $tamper) { [bool]$tamper } else { $null })
    }
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Show-Warning "[$($PolicyInfo.Name)] No se ha podido leer el estado de Microsoft Defender: $_" -NoConsole
  }

  # Valid if an enabled third-party antivirus with up-to-date signatures is registered, or Defender is fully enabled,
  # in normal (active) mode and with recent signatures
  $d = $PolicyMeta.Defender
  $defenderProblems = @(Get-AntivirusDefenderProblem -Defender $d)
  $defenderAllOn = $null -ne $d -and $defenderProblems.Count -eq 0
  $otherEnabled = @($PolicyMeta.OtherAv | Where-Object { $_.Enabled -and $_.SignaturesUpToDate }).Count -gt 0
  $PolicyMeta.IsValid = [bool]($defenderAllOn -or $otherEnabled)

  # The tool does not change the antivirus: protections disabled by tamper protection, by another product or
  # by the user must be enabled from Windows Security
  $PolicyMeta.RequiresManualAction = -not $PolicyMeta.IsValid
  # The tool never changes anything for this policy: it is only reported as a manual action
  $PolicyMeta.ManualActionOnly = -not $PolicyMeta.IsValid
  $PolicyMeta.ManualActionReason = if ($PolicyMeta.IsValid) { $null } else {
    $details = New-Object System.Collections.Generic.List[string]
    foreach ($av in @($PolicyMeta.OtherAv | Where-Object { $_.Enabled -and -not $_.SignaturesUpToDate })) {
      $details.Add("'$($av.Name)' tiene las firmas desactualizadas")
    }
    if ($null -eq $d) { $details.Add("no se ha podido leer el estado de Microsoft Defender") }
    else { foreach ($problem in $defenderProblems) { $details.Add("Microsoft Defender: $problem") } }
    $diagnosis = @()
    try {
      $diagnosis = @(Get-AntivirusDiagnosis)
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      $diagnosis = @()
    }
    foreach ($note in $diagnosis) { $details.Add($note) }
    $detailText = if ($details.Count -gt 0) { " Diagnóstico: $($details -join '; ')." } else { '' }
    "No hay ningún antivirus activo con todas sus protecciones y las firmas al día.$detailText Activa la protección antivirus y en tiempo real desde Seguridad de Windows (o el antivirus instalado), actualiza las firmas (Seguridad de Windows > Protección antivirus y contra amenazas > Buscar actualizaciones) y, si una directiva de grupo desactiva Microsoft Defender, corrígela en gpedit.msc."
  }
}

# Returns the reasons why Microsoft Defender does not count as fully on (empty list if it does)
function Get-AntivirusDefenderProblem {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Defender
  )
  $problems = New-Object System.Collections.Generic.List[string]
  if ($null -eq $Defender) { return $problems.ToArray() }
  if (-not $Defender.AMServiceEnabled) { $problems.Add('servicio antimalware desactivado') }
  if (-not $Defender.AntivirusEnabled) { $problems.Add('antivirus desactivado') }
  if (-not $Defender.AntispywareEnabled) { $problems.Add('antispyware desactivado') }
  if (-not $Defender.RealTimeProtectionEnabled) { $problems.Add('protección en tiempo real desactivada') }
  # 'Passive mode' or 'EDR Block Mode': another antivirus is the active one, Defender does not protect in real time
  if ($null -ne $Defender.AMRunningMode -and $Defender.AMRunningMode -ne 'Normal') { $problems.Add("modo '$($Defender.AMRunningMode)' (no es el antivirus activo)") }
  if ($Defender.DefenderSignaturesOutOfDate -eq $true) { $problems.Add('firmas desactualizadas') }
  elseif ($null -ne $Defender.AntivirusSignatureAge -and $Defender.AntivirusSignatureAge -gt $PolicyMeta.MaxSignatureAgeDays) {
    $problems.Add("firmas con $($Defender.AntivirusSignatureAge) días (máximo $($PolicyMeta.MaxSignatureAgeDays))")
  }
  return $problems.ToArray()
}

function Test-Policy {
  $expected = "Windows Defender (AM=On, AV=On, AS=On, RP=On, modo Normal, firmas <= $($PolicyMeta.MaxSignatureAgeDays) días)"
  $current = @()

  foreach ($item in @($PolicyMeta.OtherAv | Where-Object { $null -ne $_ })) {
    $state = if ($item.Enabled) { 'On' } else { 'Off' }
    $signatures = if ($item.SignaturesUpToDate) { 'firmas al día' } else { 'firmas desactualizadas' }
    $current += "$($item.Name) ($state, $signatures)"
  }

  if ($PolicyMeta.Defender) {
    $st = $PolicyMeta.Defender
    $amFlag = if ($st.AMServiceEnabled) { 'On' } else { 'Off' }
    $avFlag = if ($st.AntivirusEnabled) { 'On' } else { 'Off' }
    $asFlag = if ($st.AntispywareEnabled) { 'On' } else { 'Off' }
    $rpFlag = if ($st.RealTimeProtectionEnabled) { 'On' } else { 'Off' }
    $extra = @()
    if ($null -ne $st.AMRunningMode) { $extra += "modo $($st.AMRunningMode)" }
    if ($null -ne $st.AntivirusSignatureAge) { $extra += "firmas de hace $($st.AntivirusSignatureAge) días" }
    if ($st.DefenderSignaturesOutOfDate -eq $true) { $extra += 'firmas desactualizadas' }
    # Informative: tamper protection is not required
    if ($null -ne $st.IsTamperProtected) { $extra += "protección contra alteraciones=$(if ($st.IsTamperProtected) { 'On' } else { 'Off' })" }
    $extraText = if ($extra.Count -gt 0) { ", $($extra -join ', ')" } else { '' }
    $current += "Windows Defender (AM=$amFlag, AV=$avFlag, AS=$asFlag, RP=$rpFlag$extraText)"
  }

  $current = if ($current.Count -gt 0) { $current -join ', ' } else { $null }

  Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $expected -CurrentValue $current -ValidValue:$PolicyMeta.IsValid -PolicyMeta $PolicyMeta
}

function Backup-Policy {
  # Informative only: the antivirus state is not restored
  $Backup[$PolicyInfo.Name] = [PSCustomObject]@{
    Defender = $PolicyMeta.Defender
    OtherAv  = $PolicyMeta.OtherAv
  }
  Save-Backup -GroupName $GroupName -PolicyName $PolicyInfo.Name
}

function Set-Policy {
  # Nothing is changed automatically: the pending action is reported at the end of the execution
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
