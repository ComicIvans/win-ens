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
  # Debe utilizarse un valor de -1 o uno mayor o igual al de la siguiente
  DurationAllowedValues    = @(-1)
  DurationExpectedValue    = -1
  ResetComparisonMethod    = 'GreaterOrEqual'
  ResetExpectedValue       = 15
  CurrentDuration          = $null
  CurrentReset             = $null
  IsValid                  = $false
}

# Evaluates one of the two values with the comparison method configured for it
function Test-LockoutValue {
  param(
    [AllowNull()]
    [object]$Current,
    [string]$Method,
    [object]$Expected,
    [object[]]$AllowedValues
  )

  switch ($Method) {
    'AllowedValues' {
      if ($null -eq $Current -or $AllowedValues -notcontains $Current) { return $false }
      return (-not $Global:Config.EnforceMinimumPolicyValues -or $Current -eq $Expected)
    }
    { $_ -in @('GreaterOrEqual', 'LessOrEqual') } {
      return Test-PolicyNumericValue -Current $Current -Expected $Expected -Method $Method -EnforceExpectedValue:([bool]$Global:Config.EnforceMinimumPolicyValues)
    }
    Default { return $false }
  }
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

  $isDurationValid = Test-LockoutValue -Current $PolicyMeta.CurrentDuration -Method $PolicyMeta.DurationComparisonMethod `
    -Expected $PolicyMeta.DurationExpectedValue -AllowedValues $PolicyMeta.DurationAllowedValues
  $isResetValid = Test-LockoutValue -Current $PolicyMeta.CurrentReset -Method $PolicyMeta.ResetComparisonMethod `
    -Expected $PolicyMeta.ResetExpectedValue -AllowedValues $PolicyMeta.ResetAllowedValues

  $PolicyMeta.IsValid = ($isDurationValid -and $isResetValid)
}

function Test-Policy {
  $expected = "Duración=$($PolicyMeta.DurationExpectedValue); Reset=$($PolicyMeta.ResetExpectedValue)"
  $current = "Duración=$($PolicyMeta.CurrentDuration); Reset=$($PolicyMeta.CurrentReset)"
  Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $expected -CurrentValue $current -ValidValue:($PolicyMeta.IsValid)
}

function Backup-Policy {
  $Backup[$PolicyInfo.Name] = @{ LockoutDuration = $PolicyMeta.CurrentDuration; ResetLockoutCount = $PolicyMeta.CurrentReset }
  Save-Backup
}

function Set-Policy {
  Initialize-Policy
  if ($PolicyMeta.ResetExpectedValue -gt $PolicyMeta.DurationExpectedValue -and $PolicyMeta.DurationExpectedValue -ne -1) {
    throw "El valor esperado de 'Restablecer el contador de bloqueo de cuenta' ($($PolicyMeta.ResetExpectedValue)) es mayor que el valor esperado de 'Duración del bloqueo de cuenta' ($($PolicyMeta.DurationExpectedValue))."
  }
  Set-LockoutValues -Duration $PolicyMeta.DurationExpectedValue -Reset $PolicyMeta.ResetExpectedValue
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
  switch ($Global:Info.Action) {
    "Set" {
      return $PolicyMeta.IsValid
    }
    "Restore" {
      $bk = $Backup[$PolicyInfo.Name]
      if ($bk -isnot [System.Collections.IDictionary]) { return $true }
      # Values that were not defined originally cannot be removed with secedit, so they are not compared
      $durationRestored = $null -eq $bk['LockoutDuration'] -or (Test-PolicyValueEqual -Current $PolicyMeta.CurrentDuration -Expected $bk['LockoutDuration'])
      $resetRestored = $null -eq $bk['ResetLockoutCount'] -or (Test-PolicyValueEqual -Current $PolicyMeta.CurrentReset -Expected $bk['ResetLockoutCount'])
      # The restorable values match, but a value that was not defined originally now has one. With an original
      # threshold of 0 (restored in the same run) both values have no effect, so it is only reported otherwise
      $undefinedNowSet = ($null -eq $bk['LockoutDuration'] -and $null -ne $PolicyMeta.CurrentDuration) -or ($null -eq $bk['ResetLockoutCount'] -and $null -ne $PolicyMeta.CurrentReset)
      $originalThreshold = $Backup['AccountLockoutThreshold']
      $thresholdDisabled = $null -eq $originalThreshold -or "$originalThreshold" -eq '0'
      if ($durationRestored -and $resetRestored -and $undefinedNowSet -and -not $thresholdDisabled) {
        $PolicyMeta | Add-Member -NotePropertyName RestoreUnavailable -NotePropertyValue $true -Force
        $PolicyMeta | Add-Member -NotePropertyName RestoreUnavailableReason -NotePropertyValue 'La duración del bloqueo o el tiempo para restablecer el contador no estaban definidos originalmente y no se pueden eliminar con secedit, por lo que se mantienen los valores actuales.' -Force
      }
      return ($durationRestored -and $resetRestored)
    }
  }
}
