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
  IsValid              = $null
  Defender             = $null
  OtherAv              = $null
  RequiresManualAction = $false
  ManualActionOnly     = $false
  ManualActionReason   = $null
}

function Initialize-Policy {
  # Antivirus products registered in the Security Center. Bit 0x1000 of productState means "enabled"
  $products = @()
  try {
    $products = @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntivirusProduct -ErrorAction Stop)
  }
  catch {
    Show-Warning "[$($PolicyInfo.Name)] No se han podido consultar los antivirus registrados en el Centro de seguridad: $_" -NoConsole
  }
  $PolicyMeta.OtherAv = @(
    $products | Where-Object { $null -ne $_ -and "$($_.displayName)" -notmatch '^(Windows|Microsoft) Defender' } | ForEach-Object {
      [PSCustomObject]@{
        Name         = "$($_.displayName)"
        ProductState = $_.productState
        Enabled      = [bool]([int64]$_.productState -band 0x1000)
      }
    }
  )

  # Microsoft Defender status. If it cannot be read (not installed, disabled by another antivirus...), it is not enabled
  $PolicyMeta.Defender = $null
  try {
    $status = Get-MpComputerStatus -ErrorAction Stop
    $PolicyMeta.Defender = [PSCustomObject]@{
      AMServiceEnabled          = [bool]$status.AMServiceEnabled
      AntivirusEnabled          = [bool]$status.AntivirusEnabled
      AntispywareEnabled        = [bool]$status.AntispywareEnabled
      RealTimeProtectionEnabled = [bool]$status.RealTimeProtectionEnabled
    }
  }
  catch {
    Show-Warning "[$($PolicyInfo.Name)] No se ha podido leer el estado de Microsoft Defender: $_" -NoConsole
  }

  # Valid if an enabled third-party antivirus is registered or Defender is fully enabled
  $d = $PolicyMeta.Defender
  $defenderAllOn = $null -ne $d -and $d.AMServiceEnabled -and $d.AntivirusEnabled -and $d.AntispywareEnabled -and $d.RealTimeProtectionEnabled
  $otherEnabled = @($PolicyMeta.OtherAv | Where-Object { $_.Enabled }).Count -gt 0
  $PolicyMeta.IsValid = [bool]($defenderAllOn -or $otherEnabled)

  # The tool does not change the antivirus: protections disabled by tamper protection, by another product or
  # by the user must be enabled from Windows Security
  $PolicyMeta.RequiresManualAction = -not $PolicyMeta.IsValid
  # The tool never changes anything for this policy: it is only reported as a manual action
  $PolicyMeta.ManualActionOnly = -not $PolicyMeta.IsValid
  $PolicyMeta.ManualActionReason = if ($PolicyMeta.IsValid) { $null } else {
    "No hay ningún antivirus activo con todas sus protecciones. Activa la protección antivirus y en tiempo real desde Seguridad de Windows (o el antivirus instalado)."
  }
}

function Test-Policy {
  $expected = "Windows Defender (AM=On, AV=On, AS=On, RP=On)"
  $current = @()

  foreach ($item in @($PolicyMeta.OtherAv | Where-Object { $null -ne $_ })) {
    $state = if ($item.Enabled) { 'On' } else { 'Off' }
    $current += "$($item.Name) ($state)"
  }

  if ($PolicyMeta.Defender) {
    $st = $PolicyMeta.Defender
    $amFlag = if ($st.AMServiceEnabled) { 'On' } else { 'Off' }
    $avFlag = if ($st.AntivirusEnabled) { 'On' } else { 'Off' }
    $asFlag = if ($st.AntispywareEnabled) { 'On' } else { 'Off' }
    $rpFlag = if ($st.RealTimeProtectionEnabled) { 'On' } else { 'Off' }
    $current += "Windows Defender (AM=$amFlag, AV=$avFlag, AS=$asFlag, RP=$rpFlag)"
  }

  $current = if ($current.Count -gt 0) { $current -join ', ' } else { $null }

  Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $expected -CurrentValue $current -ValidValue:$PolicyMeta.IsValid
}

function Backup-Policy {
  # Informative only: the antivirus state is not restored
  $Backup[$PolicyInfo.Name] = [PSCustomObject]@{
    Defender = $PolicyMeta.Defender
    OtherAv  = $PolicyMeta.OtherAv
  }
  Save-Backup
}

function Set-Policy {
  # Nothing is changed automatically: the pending action is reported at the end of the execution
}

function Restore-Policy {
  Show-Warning "[$($PolicyInfo.Name)] Esta política no se modifica automáticamente, por lo que no hay nada que restaurar."
}

function Assert-Policy {
  switch ($Global:Info.Action) {
    "Set" {
      Initialize-Policy
      return [bool]$PolicyMeta.IsValid
    }
  }
  return $true
}
