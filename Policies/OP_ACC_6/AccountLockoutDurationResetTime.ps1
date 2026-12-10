###############################################################################
# AccountLockoutDurationResetTime.ps1
# Duración del bloqueo de cuenta y restablecimiento del contador
###############################################################################

[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name                     = 'AccountLockoutDurationResetTime'
  Description              = 'Duración de bloqueo de cuenta y restablecimiento del contador'
  Type                     = 'Custom'
  EnsMeasure               = 'op.acc.6'
  Area                     = 'System Access'
  DurationComparisonMethod = 'AllowedValues'
  # Only -1 is accepted: a locked account stays locked until an administrator unlocks it (op.acc.6). A profile that
  # widens this list (for example, GreaterOrEqual) must keep the duration greater than or equal to the reset time
  DurationAllowedValues    = @(-1)
  DurationExpectedValue    = -1
  ResetComparisonMethod    = 'GreaterOrEqual'
  # Only used by the AllowedValues method; declared so that every method is well defined
  ResetAllowedValues       = $null
  ResetExpectedValue       = 15
  CurrentDuration          = $null
  CurrentReset             = $null
  # Account lockout threshold (LockoutBadCount, policy AccountLockoutThreshold). This policy does not change it, but
  # with a threshold of 0 accounts are never locked and the duration and reset time have no effect
  CurrentThreshold         = $null
  ThresholdDisabled        = $false
  DurationResetValid       = $false
  IsValid                  = $false
  RequiresManualAction     = $false
  ManualActionOnly         = $false
  ManualActionReason       = $null
  # Shown by the engine before the policy is applied (fewer than two enabled local administrators)
  SetNotice                = $null
}

# Evaluates one of the two values with the comparison method configured for it. With -MinusOneIsUnlimited (lockout
# duration), -1 means "until an administrator unlocks the account", so the numeric methods treat it as the longest
# possible duration
function Test-LockoutValue {
  param(
    [AllowNull()]
    [object]$Current,
    [string]$Method,
    [object]$Expected,
    [AllowNull()]
    [object[]]$AllowedValues,
    [switch]$MinusOneIsUnlimited
  )

  switch ($Method) {
    'AllowedValues' {
      if ($null -eq $Current -or @($AllowedValues) -notcontains $Current) { return $false }
      return (-not (Get-PropertyValue $script:Config 'EnforceMinimumPolicyValues') -or $Current -eq $Expected)
    }
    { $_ -in @('GreaterOrEqual', 'LessOrEqual') } {
      $currentNumber = ConvertTo-PolicyNumber $Current
      $expectedNumber = ConvertTo-PolicyNumber $Expected
      if ($MinusOneIsUnlimited) {
        if ($currentNumber -eq -1) { $currentNumber = [long]::MaxValue }
        if ($expectedNumber -eq -1) { $expectedNumber = [long]::MaxValue }
      }
      if ($null -eq $currentNumber -or $null -eq $expectedNumber) { return $false }
      return Test-PolicyNumericValue -Current $currentNumber -Expected $expectedNumber -Method $Method -EnforceExpectedValue:([bool](Get-PropertyValue $script:Config 'EnforceMinimumPolicyValues'))
    }
    Default { return $false }
  }
}

# Records the manual action needed when the lockout threshold is still 0 after applying this policy: it cannot change
# the threshold, so retrying would never make it comply. Called after Set (Set-Policy and the Set check of
# Assert-Policy), never at plan time: AccountLockoutThreshold, earlier in the group, may still fix the threshold
function Update-LockoutThresholdManualAction {
  if (-not $PolicyMeta.ThresholdDisabled) { return }
  $PolicyMeta.RequiresManualAction = $true
  # Nothing else to change when the duration and the reset time already comply
  $PolicyMeta.ManualActionOnly = [bool]$PolicyMeta.DurationResetValid
  $PolicyMeta.ManualActionReason = "El umbral de bloqueo de cuenta es 0 (o no está definido), por lo que las cuentas nunca se bloquean y la duración del bloqueo no tiene efecto. Habilita y aplica la política 'AccountLockoutThreshold' (o configura el umbral en secpol.msc > Directivas de cuenta > Directiva de bloqueo de cuenta)."
}

# Returns the warning shown before applying the profile when fewer than two enabled local accounts are administrators:
# with the lockout duration -1, a locked account can only be unlocked by another administrator. $null otherwise
function Get-LockoutAdministratorNotice {
  $status = Get-LocalAdministratorStatus
  if ($status.Error) {
    return "No se ha podido comprobar cuántas cuentas de administrador local están habilitadas ($($status.Error)). Una cuenta bloqueada solo la puede desbloquear otro administrador: comprueba que existe una segunda cuenta de administrador de emergencia antes de aplicar el perfil."
  }
  $enabled = @($status.EnabledAdministrators)
  if ($enabled.Count -ge 2) { return $null }
  $names = if ($enabled.Count -gt 0) { " (" + (($enabled | ForEach-Object { "'$_'" }) -join ', ') + ")" } else { '' }
  $others = @($status.OtherMembers)
  $otherText = if ($others.Count -gt 0) { " El grupo también contiene miembros que no son cuentas locales (" + ($others -join ', ') + "); comprueba que puedan iniciar sesión en este equipo si se bloquea la cuenta local." } else { '' }
  return "Solo hay $($enabled.Count) cuenta(s) local(es) de administrador habilitada(s)$names. Con este perfil, una cuenta bloqueada solo la puede desbloquear otro administrador: crea o habilita una segunda cuenta de administrador de emergencia antes de aplicarlo.$otherText"
}

# Applies both values in the order required by Windows: the reset time cannot be greater than the lockout duration
# (unless the duration is -1, until an administrator unlocks the account). Null values are not applied
function Set-LockoutValues {
  param(
    [AllowNull()]
    [object]$Duration,
    [AllowNull()]
    [object]$Reset
  )

  $apply = {
    param([string]$Property, [object]$Value)
    if ($null -eq $Value) { return }
    $settings = [ordered]@{}
    $settings[$Property] = $Value
    Invoke-SecurityTemplate -Area $PolicyMeta.Area -Settings $settings
  }

  if ($null -ne $Duration -and ($Duration -eq -1 -or $null -eq $PolicyMeta.CurrentReset -or $Duration -ge $PolicyMeta.CurrentReset)) {
    & $apply 'LockoutDuration' $Duration
    & $apply 'ResetLockoutCount' $Reset
  }
  else {
    & $apply 'ResetLockoutCount' $Reset
    & $apply 'LockoutDuration' $Duration
  }
}

function Initialize-Policy {
  # Throws if the export fails (handled by Invoke-CustomPolicy)
  $lines = Export-SecurityPolicyLines

  $PolicyMeta.CurrentDuration = Get-SecurityPolicyLineValue -Lines $lines -Property 'LockoutDuration'
  $PolicyMeta.CurrentReset = Get-SecurityPolicyLineValue -Lines $lines -Property 'ResetLockoutCount'
  $PolicyMeta.CurrentThreshold = Get-SecurityPolicyLineValue -Lines $lines -Property 'LockoutBadCount'

  # The lists of allowed values are optional (only needed by the AllowedValues method)
  $isDurationValid = Test-LockoutValue -Current $PolicyMeta.CurrentDuration -Method $PolicyMeta.DurationComparisonMethod `
    -Expected $PolicyMeta.DurationExpectedValue -AllowedValues (Get-PropertyValue $PolicyMeta 'DurationAllowedValues') -MinusOneIsUnlimited
  $isResetValid = Test-LockoutValue -Current $PolicyMeta.CurrentReset -Method $PolicyMeta.ResetComparisonMethod `
    -Expected $PolicyMeta.ResetExpectedValue -AllowedValues (Get-PropertyValue $PolicyMeta 'ResetAllowedValues')

  # With a threshold of 0 (or none) accounts are never locked: the duration and the reset time have no effect
  $threshold = ConvertTo-PolicyNumber $PolicyMeta.CurrentThreshold
  $PolicyMeta.ThresholdDisabled = ($null -eq $threshold -or $threshold -le 0)
  $PolicyMeta.DurationResetValid = [bool]($isDurationValid -and $isResetValid)
  $PolicyMeta.IsValid = ($PolicyMeta.DurationResetValid -and -not $PolicyMeta.ThresholdDisabled)

  # Only set after Set (Update-LockoutThresholdManualAction): at plan time AccountLockoutThreshold may still fix it
  $PolicyMeta.RequiresManualAction = $false
  $PolicyMeta.ManualActionOnly = $false
  $PolicyMeta.ManualActionReason = $null

  # Warning shown by the engine before the policy is applied. Only checked when the profile is applied and the policy
  # will be changed
  $PolicyMeta.SetNotice = $null
  if ((Get-PropertyValue $script:Info 'Action') -eq 'Set' -and -not $PolicyMeta.IsValid) {
    $PolicyMeta.SetNotice = Get-LockoutAdministratorNotice
  }
}

function Test-Policy {
  $expected = "Duración=$($PolicyMeta.DurationExpectedValue); Reset=$($PolicyMeta.ResetExpectedValue); Umbral>0"
  $threshold = if ($null -ne $PolicyMeta.CurrentThreshold) { $PolicyMeta.CurrentThreshold } else { 'no definido' }
  $current = "Duración=$($PolicyMeta.CurrentDuration); Reset=$($PolicyMeta.CurrentReset); Umbral=$threshold"
  Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $expected -CurrentValue $current -ValidValue:($PolicyMeta.IsValid) -PolicyMeta $PolicyMeta
}

function Backup-Policy {
  $Backup[$PolicyInfo.Name] = @{ LockoutDuration = $PolicyMeta.CurrentDuration; ResetLockoutCount = $PolicyMeta.CurrentReset }
  Save-Backup -GroupName $GroupName -PolicyName $PolicyInfo.Name
}

function Set-Policy {
  Initialize-Policy
  if ($PolicyMeta.ResetExpectedValue -gt $PolicyMeta.DurationExpectedValue -and $PolicyMeta.DurationExpectedValue -ne -1) {
    throw "El valor esperado de 'Restablecer el contador de bloqueo de cuenta' ($($PolicyMeta.ResetExpectedValue)) es mayor que el valor esperado de 'Duración del bloqueo de cuenta' ($($PolicyMeta.DurationExpectedValue))."
  }
  Set-LockoutValues -Duration $PolicyMeta.DurationExpectedValue -Reset $PolicyMeta.ResetExpectedValue
  # This policy does not change the threshold (read by the Initialize-Policy above)
  Update-LockoutThresholdManualAction
}

function Restore-Policy {
  Initialize-Policy
  $bk = $Backup[$PolicyInfo.Name]
  if ($bk -isnot [System.Collections.IDictionary]) {
    throw "La copia de respaldo no contiene valores válidos para esta política."
  }

  # The backup file could have been modified: accept only integers (or no value)
  $duration = $bk['LockoutDuration']
  $reset = $bk['ResetLockoutCount']
  foreach ($value in @($duration, $reset)) {
    if ($null -ne $value -and $null -eq (ConvertTo-PolicyNumber $value)) {
      throw "La copia de respaldo contiene un valor no válido: '$value'."
    }
  }
  if ($null -ne $duration) { $duration = ConvertTo-PolicyNumber $duration }
  if ($null -ne $reset) { $reset = ConvertTo-PolicyNumber $reset }

  if ($null -ne $duration -and $null -ne $reset -and $reset -gt $duration -and $duration -ne -1) {
    throw "El valor original de 'Restablecer el contador de bloqueo de cuenta' ($reset) es mayor que el valor original de 'Duración del bloqueo de cuenta' ($duration)."
  }
  Set-LockoutValues -Duration $duration -Reset $reset
}

function Assert-Policy {
  Initialize-Policy
  switch ($script:Info.Action) {
    "Set" {
      # A threshold of 0 cannot be fixed by this policy: it is reported as a manual action instead of being retried
      Update-LockoutThresholdManualAction
      return $PolicyMeta.IsValid
    }
    "Restore" {
      # The threshold is not compared: restoring a threshold of 0 is legitimate
      $bk = $Backup[$PolicyInfo.Name]
      if ($bk -isnot [System.Collections.IDictionary]) { return $true }
      # Values that were not defined originally cannot be removed with secedit, so they are not compared
      $durationRestored = $null -eq $bk['LockoutDuration'] -or (Test-PolicyValueEqual -Current $PolicyMeta.CurrentDuration -Expected $bk['LockoutDuration'])
      $resetRestored = $null -eq $bk['ResetLockoutCount'] -or (Test-PolicyValueEqual -Current $PolicyMeta.CurrentReset -Expected $bk['ResetLockoutCount'])
      # The restorable values match, but a value that was not defined originally now has one. With an original
      # threshold of 0 (restored in the same run) both values have no effect, so it is only reported otherwise
      $undefinedNowSet = ($null -eq $bk['LockoutDuration'] -and $null -ne $PolicyMeta.CurrentDuration) -or ($null -eq $bk['ResetLockoutCount'] -and $null -ne $PolicyMeta.CurrentReset)
      # The threshold entry may be a self-describing entry (format 3) or a plain value (2.0.0)
      $originalThreshold = Get-BackupEntryValue -Entry $Backup['AccountLockoutThreshold']
      $thresholdDisabled = $null -eq $originalThreshold -or "$originalThreshold" -eq '0'
      if ($durationRestored -and $resetRestored -and $undefinedNowSet -and -not $thresholdDisabled) {
        $PolicyMeta | Add-Member -NotePropertyName RestoreUnavailable -NotePropertyValue $true -Force
        $PolicyMeta | Add-Member -NotePropertyName RestoreUnavailableReason -NotePropertyValue 'La duración del bloqueo o el tiempo para restablecer el contador no estaban definidos originalmente y no se pueden eliminar con secedit, por lo que se mantienen los valores actuales.' -Force
      }
      return ($durationRestored -and $resetRestored)
    }
  }
}
