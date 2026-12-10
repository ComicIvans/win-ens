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
  # Maximum age of the last security update. 30 days is the threshold of the CLARA check "Nivel de actualización"
  # (monthly security updates). The configuration key UpdateMaxDays replaces it
  MaxDaysSinceLastUpdate = 30
  DefaultMaxDays         = 30   # Value used when UpdateMaxDays is missing or not a positive integer
  LastUpdate             = $null
  LastUpdateId           = $null
  DaysSinceLastUpdate    = $null
  OsBuild                = $null   # Build.UBR of Windows, for the evidence report
  RequiresManualAction   = $false
  ManualActionOnly       = $false
  ManualActionReason     = $null
}

# Returns the last installed security or cumulative update ({ Date; Id }), or $null if it cannot be determined. Other
# updates (drivers, .NET features, Defender definitions, the Malicious Software Removal Tool) are installed almost every
# day and say nothing about the patch level of the system, so they are not counted. Pending updates are not counted
# either: optional updates and drivers would keep the policy non-compliant, and the date of the last security update
# already shows whether the monthly updates are being installed
function Get-LastWindowsUpdateDate {
  # 1. Installed updates (QFE) classified as security updates (the monthly cumulative updates are), with a date
  try {
    $hotfixes = @(Get-HotFix -ErrorAction Stop | Where-Object {
        $null -ne $_.InstalledOn -and $_.HotFixID -notin @('KB2267602', 'KB890830') -and "$(Get-PropertyValue $_ 'Description')" -eq 'Security Update'
      })
    if ($hotfixes.Count -gt 0) {
      $latest = $hotfixes | Sort-Object InstalledOn -Descending | Select-Object -First 1
      return [PSCustomObject]@{ Date = $latest.InstalledOn; Id = "$($latest.HotFixID)" }
    }
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Show-Warning "[$($PolicyInfo.Name)] No se ha podido leer la lista de actualizaciones instaladas: $_" -NoConsole
  }

  # 2. Windows Update history (local query, no connection is needed), only the categories Security Updates and Update
  # Rollups (cumulative updates). Their identifiers do not depend on the language of Windows, unlike the titles
  $securityCategories = @('0FA1201D-4330-4FA8-8AE9-B877473B6441', '28BC880E-0592-4CBF-8F95-C79B17911D5F')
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
      $isSecurity = $false
      try { $isSecurity = @($entry.Categories | Where-Object { $securityCategories -contains "$($_.CategoryID)".ToUpperInvariant() }).Count -gt 0 } catch { if (Test-WinEnsExit $_) { throw }; $isSecurity = $false }
      if (-not $isSecurity) { continue }
      if ($null -eq $latest -or $entry.Date -gt $latest.Date) {
        $id = if ("$($entry.Title)" -match '(KB\d+)') { $Matches[1] } else { "$($entry.Title)" }
        $latest = [PSCustomObject]@{ Date = $entry.Date; Id = $id }
      }
    }
    return $latest
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Show-Warning "[$($PolicyInfo.Name)] No se ha podido leer el historial de Windows Update: $_" -NoConsole
  }
  return $null
}

# Returns the maximum number of days since the last security update: the configuration key UpdateMaxDays when it holds
# a positive integer, otherwise the value of the policy
function Get-UpdateLevelMaxDays {
  $configured = ConvertTo-PolicyNumber (Get-PropertyValue $script:Config 'UpdateMaxDays')
  if ($null -ne $configured -and $configured -ge 1) { return [int]$configured }
  return [int]$PolicyMeta.DefaultMaxDays
}

# Returns the build of Windows with its update revision (for example, 26100.4061), read when the execution started.
# The revision (UBR) grows with each cumulative update, so it shows the patch level even if updates were installed late
function Get-UpdateLevelOsBuild {
  $version = Get-PropertyValue (Get-PropertyValue $script:Info 'System') 'Version'
  $build = Get-PropertyValue $version 'Build'
  if ($null -eq $build) { return $null }
  $revision = Get-PropertyValue $version 'Revision'
  if ($null -ne $revision) { return "$build.$revision" }
  return "$build"
}

function Initialize-Policy {
  $PolicyMeta.MaxDaysSinceLastUpdate = Get-UpdateLevelMaxDays
  $PolicyMeta.OsBuild = Get-UpdateLevelOsBuild
  $last = Get-LastWindowsUpdateDate
  # Older callers (and tests) may return only the date
  if ($last -is [datetime]) { $last = [PSCustomObject]@{ Date = $last; Id = $null } }
  $PolicyMeta.LastUpdate = if ($null -ne $last) { $last.Date } else { $null }
  $PolicyMeta.LastUpdateId = if ($null -ne $last) { $last.Id } else { $null }
  $PolicyMeta.DaysSinceLastUpdate = if ($PolicyMeta.LastUpdate) { [int](New-TimeSpan -Start $PolicyMeta.LastUpdate -End (Get-Date)).Days } else { $null }
  $PolicyMeta.IsValid = ($null -ne $PolicyMeta.DaysSinceLastUpdate -and $PolicyMeta.DaysSinceLastUpdate -lt $PolicyMeta.MaxDaysSinceLastUpdate)

  # Updates are never installed automatically: installing them may restart the computer or change its behaviour
  $PolicyMeta.RequiresManualAction = -not $PolicyMeta.IsValid
  # The tool never changes anything for this policy: it is only reported as a manual action
  $PolicyMeta.ManualActionOnly = -not $PolicyMeta.IsValid
  $PolicyMeta.ManualActionReason = if ($PolicyMeta.IsValid) { $null } else {
    "Instala las actualizaciones de seguridad pendientes desde Configuración > Windows Update y reinicia el equipo (la última actualización de seguridad debe tener menos de $($PolicyMeta.MaxDaysSinceLastUpdate) días)."
  }
}

function Test-Policy {
  $expected = "Última actualización de seguridad hace menos de $($PolicyMeta.MaxDaysSinceLastUpdate) días"
  $current = if ($null -ne $PolicyMeta.DaysSinceLastUpdate) {
    $date = ([datetime]$PolicyMeta.LastUpdate).ToString('yyyy-MM-dd')
    $id = if ($PolicyMeta.LastUpdateId) { "$($PolicyMeta.LastUpdateId), " } else { '' }
    "Última actualización de seguridad hace $($PolicyMeta.DaysSinceLastUpdate) días ($id$date)"
  }
  else { "No se ha podido determinar la última actualización de seguridad" }
  if ($PolicyMeta.OsBuild) { $current += "; compilación $($PolicyMeta.OsBuild)" }

  Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $expected -CurrentValue $current -ValidValue:$PolicyMeta.IsValid -PolicyMeta $PolicyMeta
}

function Backup-Policy {
  # Informative only: the update level is not restored
  $Backup[$PolicyInfo.Name] = [PSCustomObject]@{
    DaysSinceLastUpdate = $PolicyMeta.DaysSinceLastUpdate
    LastUpdateId        = $PolicyMeta.LastUpdateId
    OsBuild             = $PolicyMeta.OsBuild
  }
  Save-Backup -GroupName $GroupName -PolicyName $PolicyInfo.Name
}

function Set-Policy {
  # Nothing is installed: the pending action is reported at the end of the execution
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
