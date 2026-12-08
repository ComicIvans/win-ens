###############################################################################
# Update_Level.ps1
# Nivel de actualización
###############################################################################

[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name                   = 'Update_Level'
  Description            = 'Nivel de actualización'
  Type                   = 'Custom'
  EnsMeasure             = 'op.exp.4'
  IsValid                = $null
  MaxDaysSinceLastUpdate = 60
  LastUpdate             = $null
  DaysSinceLastUpdate    = $null
  RequiresManualAction   = $false
  ManualActionOnly       = $false
  ManualActionReason     = $null
}

# Returns the date of the last installed Windows update, or $null if it cannot be determined.
# Defender definition updates and the Malicious Software Removal Tool are installed almost every day,
# so they are not taken into account: they say nothing about the patch level of the system
function Get-LastWindowsUpdateDate {
  # 1. Installed updates (QFE) with an installation date
  try {
    $hotfixes = @(Get-HotFix -ErrorAction Stop | Where-Object { $null -ne $_.InstalledOn -and $_.HotFixID -notin @('KB2267602', 'KB890830') })
    if ($hotfixes.Count -gt 0) {
      return ($hotfixes | Sort-Object InstalledOn -Descending | Select-Object -First 1).InstalledOn
    }
  }
  catch {
    Show-Warning "[$($PolicyInfo.Name)] No se ha podido leer la lista de actualizaciones instaladas: $_" -NoConsole
  }

  # 2. Windows Update history (local query, no connection is needed)
  try {
    $session = New-Object -ComObject Microsoft.Update.Session
    $searcher = $session.CreateUpdateSearcher()
    $total = $searcher.GetTotalHistoryCount()
    if ($total -le 0) { return $null }
    $latest = $null
    foreach ($entry in @($searcher.QueryHistory(0, [Math]::Min($total, 1000)))) {
      # Operation 1 = installation; ResultCode 2 = succeeded, 3 = succeeded with errors
      if ($entry.Operation -ne 1 -or $entry.ResultCode -notin @(2, 3)) { continue }
      if ("$($entry.Title)" -match 'KB2267602|KB890830') { continue }
      $isDefinition = $false
      try { $isDefinition = @($entry.Categories | Where-Object { "$($_.CategoryID)" -eq 'E0789628-CE08-4437-BE74-2495B842F43B' }).Count -gt 0 } catch { $isDefinition = $false }
      if ($isDefinition) { continue }
      if ($null -eq $latest -or $entry.Date -gt $latest) { $latest = $entry.Date }
    }
    return $latest
  }
  catch {
    Show-Warning "[$($PolicyInfo.Name)] No se ha podido leer el historial de Windows Update: $_" -NoConsole
  }
  return $null
}

function Initialize-Policy {
  $PolicyMeta.LastUpdate = Get-LastWindowsUpdateDate
  $PolicyMeta.DaysSinceLastUpdate = if ($PolicyMeta.LastUpdate) { [int](New-TimeSpan -Start $PolicyMeta.LastUpdate -End (Get-Date)).Days } else { $null }
  $PolicyMeta.IsValid = ($null -ne $PolicyMeta.DaysSinceLastUpdate -and $PolicyMeta.DaysSinceLastUpdate -lt $PolicyMeta.MaxDaysSinceLastUpdate)

  # Updates are never installed automatically: installing them may restart the computer or change its behaviour
  $PolicyMeta.RequiresManualAction = -not $PolicyMeta.IsValid
  # The tool never changes anything for this policy: it is only reported as a manual action
  $PolicyMeta.ManualActionOnly = -not $PolicyMeta.IsValid
  $PolicyMeta.ManualActionReason = if ($PolicyMeta.IsValid) { $null } else {
    "Instala las actualizaciones pendientes desde Configuración > Windows Update y reinicia el equipo."
  }
}

function Test-Policy {
  $expected = "Última actualización hace menos de $($PolicyMeta.MaxDaysSinceLastUpdate) días"
  $current = if ($null -ne $PolicyMeta.DaysSinceLastUpdate) { "Última actualización hace $($PolicyMeta.DaysSinceLastUpdate) días" } else { "No se ha podido determinar" }

  Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $expected -CurrentValue $current -ValidValue:$PolicyMeta.IsValid
}

function Backup-Policy {
  # Informative only: the update level is not restored
  $Backup[$PolicyInfo.Name] = [PSCustomObject]@{
    DaysSinceLastUpdate = $PolicyMeta.DaysSinceLastUpdate
  }
  Save-Backup
}

function Set-Policy {
  # Nothing is installed: the pending action is reported at the end of the execution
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
