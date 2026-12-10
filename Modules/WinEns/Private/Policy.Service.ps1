###############################################################################
# Policy.Service.ps1
# Execution of service policies
###############################################################################

# Converts a service start type (name or number) to the number used in the registry 'Start' value.
# Returns $null if it is not a valid start type
function ConvertTo-ServiceStartValue {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )

  if ($null -eq $Value) { return $null }
  $number = ConvertTo-PolicyNumber $Value
  if ($null -ne $number) {
    if ($number -ge 0 -and $number -le 4) { return [int]$number }
    return $null
  }
  switch ("$Value") {
    'Boot' { return 0 }
    'System' { return 1 }
    'Automatic' { return 2 }
    # Name used by Get-Service/Set-Service in PowerShell 7 for an automatic service with a delayed start
    'AutomaticDelayedStart' { return 2 }
    'Manual' { return 3 }
    'Disabled' { return 4 }
  }
  return $null
}

# Converts a service start type (name or number) to its name ('Automatic', 'Manual', 'Disabled'...), the form stored
# in backups and shown in reports. Returns $null if it is not a valid start type
function ConvertTo-ServiceStartName {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )

  $number = ConvertTo-ServiceStartValue $Value
  if ($null -eq $number) { return $null }
  return @('Boot', 'System', 'Automatic', 'Manual', 'Disabled')[$number]
}

# Registry key of a service
function Get-ServiceRegistryPath {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ServiceName
  )
  return "HKLM:\SYSTEM\CurrentControlSet\Services\$ServiceName"
}

# Reads the 'Start' value of a service from the registry (the value the service will have after a restart).
# Returns $null if it cannot be read
function Get-ServiceRegistryStart {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ServiceName
  )
  try {
    $value = Get-ItemPropertyValue -LiteralPath (Get-ServiceRegistryPath -ServiceName $ServiceName) -Name 'Start' -ErrorAction Stop
    return (ConvertTo-ServiceStartValue $value)
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    return $null
  }
}

# True if an automatic service starts with a delay (registry value DelayedAutostart = 1). It is read from the registry,
# which works the same in Windows PowerShell 5.1 and PowerShell 7
function Get-ServiceDelayedAutoStart {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ServiceName
  )
  try {
    $value = Get-ItemPropertyValue -LiteralPath (Get-ServiceRegistryPath -ServiceName $ServiceName) -Name 'DelayedAutostart' -ErrorAction Stop
    return ((ConvertTo-PolicyNumber $value) -eq 1)
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    return $false
  }
}

# Runs sc.exe with the given arguments and returns its output; $LASTEXITCODE keeps its exit code. The tests mock this
# function, not sc.exe: in Windows PowerShell, mocking sc.exe also tries to replace the read-only alias 'sc'
# (Set-Content), which fails when errors stop the execution
function Invoke-ServiceControl {
  param(
    [Parameter(Mandatory = $true)]
    [string[]]$Arguments
  )
  return (& sc.exe @Arguments 2>&1)
}

# Turns the delayed start of an automatic service on or off with sc.exe (Set-Service cannot do it in Windows
# PowerShell 5.1). Throws on failure
function Set-ServiceDelayedAutoStart {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ServiceName,
    [Parameter(Mandatory = $true)]
    [bool]$Delayed
  )
  # The name is passed as an argument, never parsed by a shell, but it must still be a service name
  if ($ServiceName -notmatch '^[A-Za-z0-9_.\-]+$') {
    throw "Nombre de servicio no válido: '$ServiceName'."
  }
  $mode = if ($Delayed) { 'delayed-auto' } else { 'auto' }
  $output = Invoke-ServiceControl -Arguments @('config', $ServiceName, 'start=', $mode)
  $exitCode = $LASTEXITCODE
  if ($exitCode -ne 0) {
    throw "sc.exe config ha terminado con el código $exitCode. $($output -join ' ')"
  }
}

# True if a failed Set-Service was rejected by Windows because the service is protected (access denied). The error is
# usually an InvalidOperationException or ServiceCommandException whose inner exception is a Win32Exception with code 5
function Test-ServiceAccessDenied {
  param(
    [Parameter(Mandatory = $true)]
    [System.Management.Automation.ErrorRecord]$ErrorRecord
  )
  $exception = $ErrorRecord.Exception
  $depth = 0
  while ($null -ne $exception -and $depth -lt 10) {
    if ($exception -is [System.UnauthorizedAccessException]) { return $true }
    if ($exception -is [System.ComponentModel.Win32Exception] -and $exception.NativeErrorCode -eq 5) { return $true }
    # E_ACCESSDENIED (0x80070005)
    if ($exception.HResult -eq -2147024891) { return $true }
    $exception = $exception.InnerException
    $depth++
  }
  return $false
}

# True if the policy is a justified exception without an alternative value (PolicyExceptions in config.json): it is
# reported, but neither applied nor restored
function Test-ServiceJustifiedException {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )
  $exception = Get-PropertyValue $PolicyMeta 'Exception'
  return ($null -ne $exception -and -not [bool](Get-PropertyValue $exception 'HasValue'))
}

# True if a manual action has already been recorded for the policy in this execution (for example, a service protected
# by Windows): the validation loop does not retry it
function Test-ServiceManualActionRecorded {
  param(
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter(Mandatory = $true)]
    [string]$PolicyName
  )
  $manualActions = Get-PropertyValue $script:Info 'ManualActions'
  return (@(@($manualActions) | Where-Object { $_ -and $_.Group -eq $GroupName -and $_.Policy -eq $PolicyName }).Count -gt 0)
}

# Evaluates the start type of a service (as a number) against the policy: the expected start type, or one of its
# AllowedValues when the policy declares them. Throws if the policy is not well defined
function Test-ServicePolicyCompliance {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter()]
    [AllowNull()]
    [object]$StartValue
  )

  $expectedStart = ConvertTo-ServiceStartValue $PolicyMeta.ExpectedValue
  $allowedValues = Get-PropertyValue $PolicyMeta 'AllowedValues'
  if ($null -ne $allowedValues -or (Get-PropertyValue $PolicyMeta 'ComparisonMethod') -eq 'AllowedValues') {
    if (@($allowedValues | Where-Object { $null -ne $_ }).Count -eq 0) {
      throw "No se han definido valores permitidos para esta política."
    }
    $allowedStarts = foreach ($allowed in @($allowedValues)) {
      $allowedStart = ConvertTo-ServiceStartValue $allowed
      if ($null -eq $allowedStart) {
        throw "La lista de valores permitidos contiene un tipo de inicio no válido: '$allowed'."
      }
      $allowedStart
    }
    if ($null -eq $StartValue -or @($allowedStarts) -notcontains $StartValue) { return $false }
    # Like registry policies: with EnforceMinimumPolicyValues only the expected value complies
    if (Get-PropertyValue $script:Config 'EnforceMinimumPolicyValues') {
      return ($StartValue -eq $expectedStart)
    }
    return $true
  }

  if ($null -eq $StartValue -or $null -eq $expectedStart) { return $false }
  return ($StartValue -eq $expectedStart)
}

# Reads a service entry of a backup: the value of version 2.0.0 (the start type as a number or a name) or a format 3
# entry (@{ WinEnsBackupEntry = 3; Value; Exists; ServiceName; StartType; Delayed }). Returns $null if there is no entry
function ConvertFrom-ServiceBackupEntry {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Entry
  )

  if ($null -eq $Entry) { return $null }

  if ($Entry -is [System.Collections.IDictionary] -or $Entry -is [System.Management.Automation.PSCustomObject]) {
    $format = ConvertTo-PolicyNumber (Get-PropertyValue $Entry 'WinEnsBackupEntry')
    $existsValue = Get-PropertyValue $Entry 'Exists' -Default $true
    $exists = if ($existsValue -is [bool]) { $existsValue } else { $null }
    $startSource = Get-PropertyValue $Entry 'StartType'
    if ($null -eq $startSource) { $startSource = Get-PropertyValue $Entry 'Value' }
    $start = ConvertTo-ServiceStartValue $startSource
    $delayedValue = Get-PropertyValue $Entry 'Delayed'
    $delayedIsValid = $null -eq $delayedValue -or $delayedValue -is [bool]
    $serviceName = Get-PropertyValue $Entry 'ServiceName'
    $valid = ($format -eq 3) -and ($null -ne $exists) -and $delayedIsValid -and (-not $exists -or $null -ne $start)
    return [PSCustomObject]@{
      Format      = 3
      Valid       = [bool]$valid
      Start       = $start
      Delayed     = $(if ($delayedValue -is [bool]) { $delayedValue } else { $null })
      ServiceName = $(if ($null -ne $serviceName) { "$serviceName" } else { $null })
      Exists      = [bool]$exists
      Display     = "$startSource"
    }
  }

  $legacyStart = ConvertTo-ServiceStartValue $Entry
  return [PSCustomObject]@{
    Format      = 2
    Valid       = ($null -ne $legacyStart)
    Start       = $legacyStart
    Delayed     = $null
    ServiceName = $null
    Exists      = $true
    Display     = "$Entry"
  }
}

# Builds the format 3 backup entry of a service policy from its current state (action Initialize)
function New-ServiceBackupEntry {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )
  $startName = ConvertTo-ServiceStartName $PolicyMeta.CurrentValue
  return [ordered]@{
    WinEnsBackupEntry = 3
    Value             = $startName
    Exists            = $true
    ServiceName       = "$($PolicyMeta.ServiceName)"
    StartType         = $startName
    Delayed           = [bool](Get-PropertyValue $PolicyMeta 'CurrentDelayed' -Default $false)
  }
}

# True if the current state of the service matches a backup entry read by ConvertFrom-ServiceBackupEntry. The delayed
# start is only compared for format 3 entries of automatic services, when the current flag is known
function Test-ServiceRestoreMatch {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$Entry
  )
  $currentStart = ConvertTo-ServiceStartValue $PolicyMeta.CurrentValue
  if ($null -eq $currentStart -or $currentStart -ne $Entry.Start) { return $false }
  if ($Entry.Start -eq 2 -and $null -ne $Entry.Delayed) {
    $currentDelayed = Get-PropertyValue $PolicyMeta 'CurrentDelayed'
    if ($null -ne $currentDelayed -and [bool]$currentDelayed -ne $Entry.Delayed) { return $false }
  }
  return $true
}

# Returns the reason why a backup entry cannot be restored on the current service, or $null if it can be restored
function Get-ServiceRestoreBlocker {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$Entry
  )
  if ($Entry.ServiceName -and $Entry.ServiceName -ne "$($PolicyMeta.ServiceName)") {
    return "La definición de la política ha cambiado desde la copia: la copia es del servicio '$($Entry.ServiceName)' y la política ahora ajusta '$($PolicyMeta.ServiceName)'."
  }
  if ((Get-PropertyValue $PolicyMeta 'ServiceInstalled') -eq $false) {
    return "El servicio '$($PolicyMeta.ServiceName)' no está instalado en el equipo, por lo que no se puede restaurar el valor de la copia."
  }
  if (-not $Entry.Exists) {
    return "El servicio '$($PolicyMeta.ServiceName)' no estaba instalado cuando se hizo la copia, por lo que no hay un tipo de inicio que restaurar."
  }
  return $null
}

# Records a service that stays running after being disabled, until the computer is restarted. The list is kept in the
# run information (Info.ServicesPendingRestart), for the final summary and the evidence report
function Add-ServicePendingRestart {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ServiceName
  )
  if ($null -eq $script:Info) { return }
  # Get-PropertyValue returns an array as one object: it is assigned first, then enumerated
  $pending = Get-PropertyValue $script:Info 'ServicesPendingRestart'
  $current = @(@($pending) | Where-Object { $_ })
  if ($current -contains $ServiceName) { return }
  $updated = $current + @($ServiceName)
  if ($script:Info -is [System.Collections.IDictionary]) { $script:Info['ServicesPendingRestart'] = $updated }
  else { $script:Info | Add-Member -NotePropertyName ServicesPendingRestart -NotePropertyValue $updated -Force }
}

# After a service has been disabled: if it is still running, it is stopped when StopDisabledServices is enabled, or
# reported as running until the computer is restarted. Stopping it never ends the execution with an error
function Invoke-DisabledServiceStop {
  param(
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyInfo,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )

  $label = "[$GroupName] [$($PolicyInfo.Name)]"
  $serviceName = "$($PolicyMeta.ServiceName)"
  # Reading the status or the dependents of a service asks the service control manager, which can fail: the start type
  # has already been changed, so any failure here is only a warning
  try {
    $svc = Get-Service -Name $serviceName -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $svc -or "$(Get-PropertyValue $svc 'Status')" -eq 'Stopped') { return }

    if (-not (Get-PropertyValue $script:Config 'StopDisabledServices')) {
      Show-Warning "$label El servicio '$serviceName' está deshabilitado, pero sigue en ejecución hasta que se reinicie el equipo."
      Add-ServicePendingRestart -ServiceName $serviceName
      return
    }

    # Stop-Service -Force also stops the services that depend on this one
    $dependentServices = Get-PropertyValue $svc 'DependentServices'
    $dependents = @(@($dependentServices) | Where-Object { $_ -and "$(Get-PropertyValue $_ 'Status')" -ne 'Stopped' } |
        ForEach-Object { "$(Get-PropertyValue $_ 'Name')" })
    if ($dependents.Count -gt 0) {
      Show-Warning "$label Al detener el servicio '$serviceName' también se detendrán los servicios que dependen de él: $($dependents -join ', ')."
    }
    Stop-Service -Name $serviceName -Force -ErrorAction Stop
    Show-Info -Message "$label Servicio '$serviceName' detenido."
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Show-Warning "$label No se ha podido detener el servicio '$serviceName', que seguirá en ejecución hasta que se reinicie el equipo: $_"
    Add-ServicePendingRestart -ServiceName $serviceName
  }
}

# Changes the start type of a service (and its delayed start, when -Delayed is given for an automatic service).
# Returns 'Applied', 'PendingReboot' (Set-Service failed and the value was written to the registry: it takes effect
# after a restart), 'Protected' (Windows denied access: reported as a manual action, nothing is written) or 'Failed'
function Set-ServiceStartType {
  param(
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyInfo,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter(Mandatory = $true)]
    [int]$StartValue,
    [Parameter()]
    [AllowNull()]
    [object]$Delayed,
    [Parameter(Mandatory = $true)]
    [ValidateSet('Set', 'Restore')]
    [string]$Operation
  )

  $label = "[$GroupName] [$($PolicyInfo.Name)]"
  $serviceName = "$($PolicyMeta.ServiceName)"
  $startName = ConvertTo-ServiceStartName $StartValue
  $failureText = if ($Operation -eq 'Set') { 'ajustar la política' } else { 'restaurar la copia de respaldo' }

  try {
    Set-Service -Name $serviceName -StartupType $startName -ErrorAction Stop
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    $setServiceError = $_

    if (Test-ServiceAccessDenied -ErrorRecord $setServiceError) {
      # Services protected by Windows reject the change: writing their registry key behind the back of the service
      # control manager is not done
      $reason = "Servicio protegido por Windows; no se modifica. Si es necesario, ajusta manualmente su tipo de inicio a '$startName'."
      $null = Show-Warning "$label $reason"
      $null = Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason $reason
      $PolicyMeta | Add-Member -NotePropertyName ServiceProtected -NotePropertyValue $true -Force
      return 'Protected'
    }

    # Other failures: the start type is written to the registry 'Start' value, which takes effect after a restart
    try {
      $svcRegPath = Get-ServiceRegistryPath -ServiceName $serviceName
      if (-not (Test-Path -LiteralPath $svcRegPath)) {
        throw "No existe la clave de servicio en el registro: $svcRegPath"
      }
      New-ItemProperty -LiteralPath $svcRegPath -Name 'Start' -Value $StartValue -PropertyType DWord -Force -ErrorAction Stop | Out-Null
      if ($StartValue -eq 2 -and $null -ne $Delayed) {
        New-ItemProperty -LiteralPath $svcRegPath -Name 'DelayedAutostart' -Value ([int][bool]$Delayed) -PropertyType DWord -Force -ErrorAction Stop | Out-Null
      }
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      $null = Exit-WithError "$label No se ha podido $failureText ni con Set-Service ($setServiceError) ni a través del registro: $_"
      return 'Failed'
    }

    $PolicyMeta | Add-Member -NotePropertyName PendingReboot -NotePropertyValue $true -Force
    $PolicyMeta | Add-Member -NotePropertyName PendingStartValue -NotePropertyValue $StartValue -Force
    $null = Show-Warning "$label Set-Service ha fallado ($setServiceError). El tipo de inicio '$startName' se ha escrito en el registro: pendiente de reinicio."
    return 'PendingReboot'
  }

  # Delayed start of an automatic service (only restored from format 3 backups)
  if ($StartValue -eq 2 -and $null -ne $Delayed -and (Get-ServiceDelayedAutoStart -ServiceName $serviceName) -ne [bool]$Delayed) {
    try {
      Set-ServiceDelayedAutoStart -ServiceName $serviceName -Delayed ([bool]$Delayed)
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      $null = Exit-WithError "$label No se ha podido $failureText (inicio retrasado del servicio): $_"
      return 'Failed'
    }
  }
  return 'Applied'
}

# Handles the execution of service policies
function Invoke-ServicePolicy {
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

  $label = "[$GroupName] [$($PolicyInfo.Name)]"
  $notInstalled = (Get-PropertyValue $PolicyMeta 'ServiceInstalled') -eq $false

  switch ($Action) {
    "Initialize" {
      # Detect service presence
      $svc = Get-Service -Name $PolicyMeta.ServiceName -ErrorAction SilentlyContinue | Select-Object -First 1
      if (-not $svc) {
        # A service that is not installed cannot be enabled nor abused: the policy does not apply and is compliant,
        # whatever its expected start type. It is reported, never omitted silently
        $PolicyMeta.CurrentValue = 'No instalado'
        $PolicyMeta.IsValid = $true
        $PolicyMeta | Add-Member -NotePropertyName ServiceInstalled -NotePropertyValue $false -Force
        $PolicyMeta | Add-Member -NotePropertyName CurrentDelayed -NotePropertyValue $null -Force
        $PolicyMeta | Add-Member -NotePropertyName NotApplicable -NotePropertyValue 'Servicio no instalado en el equipo' -Force
        $PolicyMeta.Initialized = $true
        return
      }
      $PolicyMeta | Add-Member -NotePropertyName ServiceInstalled -NotePropertyValue $true -Force

      # After the registry fallback, the service control manager keeps the old start type until a restart: the value
      # that will be effective is the registry one
      if (Get-PropertyValue $PolicyMeta 'PendingReboot') {
        $currentStart = Get-ServiceRegistryStart -ServiceName $PolicyMeta.ServiceName
      }
      else {
        $currentStart = ConvertTo-ServiceStartValue $svc.StartType
      }
      # The start type is kept as text ('Automatic', 'Manual', 'Disabled'...)
      $PolicyMeta.CurrentValue = if ($null -ne $currentStart) { ConvertTo-ServiceStartName $currentStart } else { "$($svc.StartType)" }
      $currentDelayed = if ($currentStart -eq 2) { [bool](Get-ServiceDelayedAutoStart -ServiceName $PolicyMeta.ServiceName) } else { $false }
      $PolicyMeta | Add-Member -NotePropertyName CurrentDelayed -NotePropertyValue $currentDelayed -Force

      $PolicyMeta.IsValid = $false
      try {
        $PolicyMeta.IsValid = Test-ServicePolicyCompliance -PolicyMeta $PolicyMeta -StartValue $currentStart
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Exit-WithError "$label $_"
        return
      }
      $PolicyMeta.Initialized = $true
    }
    "Test" {
      Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $PolicyMeta.ExpectedValue -CurrentValue $PolicyMeta.CurrentValue -ValidValue:$PolicyMeta.IsValid -PolicyMeta $PolicyMeta
    }
    "Backup" {
      if ($notInstalled) {
        Show-Info -Message "$label Servicio no instalado: no se guarda copia de respaldo." -NoConsole
        return
      }
      # Take a backup
      Show-Info -Message "$label Creando copia de respaldo..." -NoConsole
      $Backup[$PolicyInfo.Name] = New-ServiceBackupEntry -PolicyMeta $PolicyMeta
      Save-Backup -GroupName $GroupName -PolicyName $PolicyInfo.Name
    }
    "Set" {
      if ($notInstalled) {
        Show-Info -Message "$label Servicio no instalado: no se realizará ninguna acción."
        return
      }
      if (Test-ServiceJustifiedException -PolicyMeta $PolicyMeta) {
        Show-Info -Message "$label Excepción justificada en la configuración: no se modifica."
        return
      }
      if ($PolicyMeta.IsValid) {
        Show-Info -Message "$label La política ya cumplía con el perfil."
        return
      }

      # Apply the policy
      Show-Info -Message "$label Ajustando política..." -NoConsole
      $targetStart = ConvertTo-ServiceStartValue $PolicyMeta.ExpectedValue
      if ($null -eq $targetStart) {
        Exit-WithError "$label Tipo de inicio esperado '$($PolicyMeta.ExpectedValue)' no soportado."
        return
      }
      $result = Set-ServiceStartType -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -StartValue $targetStart -Operation Set
      if ($result -eq 'Applied') {
        Show-Success "$label Política ajustada correctamente."
        if ($targetStart -eq 4) {
          Invoke-DisabledServiceStop -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta
        }
      }
    }
    "Restore" {
      $entry = ConvertFrom-ServiceBackupEntry $Backup[$PolicyInfo.Name]
      if ($null -eq $entry) {
        Show-Warning -Message "$label La copia de respaldo no contiene un valor para este servicio, por lo que se mantiene el valor actual."
        return
      }
      if (Test-ServiceJustifiedException -PolicyMeta $PolicyMeta) {
        Show-Info -Message "$label Excepción justificada en la configuración: no se restaura."
        return
      }
      # The backup file could have been modified: accept only valid start types (0-4 or their names)
      if (-not $entry.Valid) {
        Exit-WithError "$label La copia de respaldo contiene un tipo de inicio no válido: '$($entry.Display)'."
        return
      }
      # Never write to a service other than the one in the backup, nor to a service that is not installed
      $blocker = Get-ServiceRestoreBlocker -PolicyMeta $PolicyMeta -Entry $entry
      if ($blocker) {
        Show-Warning -Message "$label $blocker"
        Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason $blocker
        return
      }
      if (Test-ServiceRestoreMatch -PolicyMeta $PolicyMeta -Entry $entry) {
        Show-Info -Message "$label La política ya tenía el valor original. No se realizará ninguna acción."
        return
      }

      Show-Info -Message "$label Restaurando copia de respaldo..." -NoConsole
      Register-AppliedChange
      $result = Set-ServiceStartType -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -StartValue $entry.Start -Delayed $entry.Delayed -Operation Restore
      if ($result -eq 'Applied') {
        Show-Success "$label Copia de respaldo restaurada."
      }
    }
    "RestorePending" {
      $entry = ConvertFrom-ServiceBackupEntry $Backup[$PolicyInfo.Name]
      if ($null -eq $entry) {
        $reason = 'La copia de respaldo no contiene un valor para este servicio, por lo que se mantiene el valor actual.'
        Show-Warning -Message "$label $reason"
        Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $true -Unavailable -Reason $reason
        return
      }
      if (Test-ServiceJustifiedException -PolicyMeta $PolicyMeta) {
        # Not restored and not a manual action: the organisation keeps its own value
        Show-Info -Message "$label Excepción justificada en la configuración: no se restaura."
        $PolicyMeta | Add-Member -NotePropertyName RestorePending -NotePropertyValue $false -Force
        $PolicyMeta | Add-Member -NotePropertyName RestoreUnavailable -NotePropertyValue $true -Force
        return
      }
      # An invalid start type is planned, so that the restore reports it
      if (-not $entry.Valid) {
        Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $true
        return
      }
      $blocker = Get-ServiceRestoreBlocker -PolicyMeta $PolicyMeta -Entry $entry
      if ($blocker) {
        if ($notInstalled -and -not $entry.Exists) {
          # The service did not exist when the backup was taken and it does not exist now: nothing changes
          Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $false
          return
        }
        Show-Warning -Message "$label $blocker"
        Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $true -Unavailable -Reason $blocker
        return
      }
      $pending = -not (Test-ServiceRestoreMatch -PolicyMeta $PolicyMeta -Entry $entry)
      Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $pending
    }
    "Assert" {
      # Policies that cannot be adjusted (protected services, justified exceptions) are not retried: retrying could
      # only end the validation loop with an error
      if ((Get-PropertyValue $PolicyMeta 'ServiceProtected') -or (Test-ServiceJustifiedException -PolicyMeta $PolicyMeta) -or
        (Test-ServiceManualActionRecorded -GroupName $GroupName -PolicyName $PolicyInfo.Name)) {
        return
      }
      Invoke-ServicePolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Initialize"
      if ((Get-PropertyValue $PolicyMeta 'ServiceInstalled') -eq $false) { return }
      switch (Get-PropertyValue $script:Info 'Action') {
        "Set" {
          if (-not $PolicyMeta.IsValid) {
            $script:AnyPolicyNotValidated = $true
            Show-Warning -Message "$label La política se encuentra desajustada. Reintentando..."
            Invoke-ServicePolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Set"
          }
        }
        "Restore" {
          $entry = ConvertFrom-ServiceBackupEntry $Backup[$PolicyInfo.Name]
          if ($null -ne $entry -and $entry.Valid -and -not (Get-ServiceRestoreBlocker -PolicyMeta $PolicyMeta -Entry $entry) -and
            -not (Test-ServiceRestoreMatch -PolicyMeta $PolicyMeta -Entry $entry)) {
            $script:AnyPolicyNotValidated = $true
            Show-Warning -Message "$label La política no tiene el valor original. Reintentando..."
            Invoke-ServicePolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Restore"
          }
        }
      }
    }
    Default {
      Exit-WithError "$label Acción '$($Action)' no soportada."
      return
    }
  }
}
