###############################################################################
# PolicyCommon.ps1
# Comparison of policy values and state shared by every policy type
###############################################################################

# Compares two policy values. Lists (e.g. REG_MULTI_SZ) are compared element by element,
# instead of using -eq, which filters arrays instead of comparing them
function Test-PolicyValueEqual {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Current,
    [Parameter()]
    [AllowNull()]
    [object]$Expected
  )

  if ($null -eq $Current -and $null -eq $Expected) { return $true }
  if ($null -eq $Current -or $null -eq $Expected) { return $false }

  $currentIsList = $Current -is [System.Collections.IEnumerable] -and $Current -isnot [string]
  $expectedIsList = $Expected -is [System.Collections.IEnumerable] -and $Expected -isnot [string]
  if ($currentIsList -or $expectedIsList) {
    $currentItems = @($Current | ForEach-Object { "$_" })
    $expectedItems = @($Expected | ForEach-Object { "$_" })
    if ($currentItems.Count -ne $expectedItems.Count) { return $false }
    for ($i = 0; $i -lt $currentItems.Count; $i++) {
      if ($currentItems[$i] -ne $expectedItems[$i]) { return $false }
    }
    return $true
  }

  return [bool]($Current -eq $Expected)
}

# Converts a policy value to a 64-bit integer, or returns $null if it is not an integer
function ConvertTo-PolicyNumber {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )

  if ($null -eq $Value -or $Value -is [bool]) { return $null }
  if ($Value -is [System.Collections.IEnumerable] -and $Value -isnot [string]) { return $null }
  $text = "$Value".Trim()
  if ($text -notmatch '^-?\d+$') { return $null }
  return [long]$text
}

# Evaluates the numeric comparison methods (LessOrEqual / GreaterOrEqual), including the optional
# MinimumValue and MaximumValue bounds. Without a lower bound, values such as 0 or -1, which usually
# mean "disabled" (no lockout, passwords never expire, no inactivity limit...), would be accepted
function Test-PolicyNumericValue {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Current,
    [Parameter(Mandatory = $true)]
    [object]$Expected,
    [Parameter(Mandatory = $true)]
    [ValidateSet('LessOrEqual', 'GreaterOrEqual')]
    [string]$Method,
    [Parameter()]
    [AllowNull()]
    [object]$MinimumValue,
    [Parameter()]
    [AllowNull()]
    [object]$MaximumValue,
    [Parameter()]
    [switch]$EnforceExpectedValue
  )

  $currentNumber = ConvertTo-PolicyNumber $Current
  $expectedNumber = ConvertTo-PolicyNumber $Expected
  if ($null -eq $currentNumber -or $null -eq $expectedNumber) { return $false }

  if ($Method -eq 'LessOrEqual' -and $currentNumber -gt $expectedNumber) { return $false }
  if ($Method -eq 'GreaterOrEqual' -and $currentNumber -lt $expectedNumber) { return $false }

  $minimumNumber = ConvertTo-PolicyNumber $MinimumValue
  if ($null -ne $minimumNumber -and $currentNumber -lt $minimumNumber) { return $false }
  $maximumNumber = ConvertTo-PolicyNumber $MaximumValue
  if ($null -ne $maximumNumber -and $currentNumber -gt $maximumNumber) { return $false }

  if ($EnforceExpectedValue -and $currentNumber -ne $expectedNumber) { return $false }
  return $true
}

# Splits a policy value into trimmed, non-empty text tokens. A string is a comma-separated list (REG_SZ values, secedit
# lines); a list (REG_MULTI_SZ values, arrays) keeps each element whole, even if it contains a comma. Shared by the
# registry sets and the user rights (PrivilegeSet) of security policies
function Get-PolicyValueToken {
  param (
    [Parameter()]
    [AllowNull()]
    [object]$Source
  )

  if ($null -eq $Source) { return , @() }

  # Assigned in each branch: assigning the result of an 'if' would unroll a list
  if ($Source -is [string]) { $items = $Source.Split(',', [System.StringSplitOptions]::RemoveEmptyEntries) }
  elseif ($Source -is [System.Array]) { $items = $Source }
  elseif ($Source -is [System.Collections.IEnumerable]) {
    # Copied element by element: @($Source) on the [object] parameter fails ('Argument types do not match') for a
    # generic List[object]
    $copy = New-Object System.Collections.Generic.List[object]
    foreach ($element in $Source) { $copy.Add($element) }
    $items = $copy.ToArray()
  }
  else { $items = @($Source) }

  $tokens = @(foreach ($v in $items) {
      if ($null -eq $v) { continue }
      $t = "$v".Trim()
      if ($t) { $t }
    })
  return , $tokens
}

# Normalizes a comma-separated string or a list into a sorted set of unique, trimmed strings (case-insensitive)
function ConvertTo-RegistryNormalizedSet {
  param (
    [Parameter()]
    [AllowNull()]
    [object]$Source
  )

  # Assigned first: @() around the call would wrap the returned list in another array
  $tokens = Get-PolicyValueToken -Source $Source
  return , (@($tokens | Sort-Object -Unique))
}

# True if every element of the current list is in the expected list (case-insensitive). Used by the 'Subset' method
function Test-PolicySubset {
  param (
    [Parameter()]
    [AllowNull()]
    [object]$Current,
    [Parameter()]
    [AllowNull()]
    [object]$Expected
  )

  $expectedSet = ConvertTo-RegistryNormalizedSet -Source $Expected
  $currentSet = ConvertTo-RegistryNormalizedSet -Source $Current
  foreach ($item in $currentSet) {
    # -contains compares strings case-insensitively
    if ($expectedSet -notcontains $item) { return $false }
  }
  return $true
}

# Evaluates a value against the comparison method of a policy. Shared by registry (HKLM and per-user) and security
# policies; the methods that only one type uses (PrivilegeSet) stay in that type. Throws if the policy is not well
# defined (no AllowedValues for 'AllowedValues', unsupported method), so that the caller reports it.
# - ExactSet: a missing value ($null) and an empty list are different, unless both are missing (see README).
# - Subset: the current list must be contained in the expected list; a missing value does not comply (Set writes
#   the expected list), an empty list does.
function Test-PolicyCompliance {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )

  $enforce = [bool](Get-PropertyValue $script:Config 'EnforceMinimumPolicyValues')
  $expectedValue = Get-PropertyValue $PolicyMeta 'ExpectedValue'
  switch (Get-PropertyValue $PolicyMeta 'ComparisonMethod') {
    "AllowedValues" {
      $allowedValues = Get-PropertyValue $PolicyMeta 'AllowedValues'
      if ($null -eq $allowedValues) {
        throw "No se han definido valores permitidos para esta política."
      }
      if ($allowedValues -contains $Value) {
        return [bool](-not $enforce -or $Value -eq $expectedValue)
      }
      return $false
    }
    { $_ -in @("GreaterOrEqual", "LessOrEqual") } {
      return [bool](Test-PolicyNumericValue -Current $Value -Expected $expectedValue -Method $PolicyMeta.ComparisonMethod `
          -MinimumValue (Get-PropertyValue $PolicyMeta 'MinimumValue') -MaximumValue (Get-PropertyValue $PolicyMeta 'MaximumValue') -EnforceExpectedValue:$enforce)
    }
    "ExactSet" {
      if ($null -eq $Value -or $null -eq $expectedValue) {
        return ($null -eq $Value -and $null -eq $expectedValue)
      }
      $currentSet = ConvertTo-RegistryNormalizedSet -Source $Value
      $expectedSet = ConvertTo-RegistryNormalizedSet -Source $expectedValue
      return (-not (Compare-Object -ReferenceObject $currentSet -DifferenceObject $expectedSet))
    }
    "Subset" {
      if ($null -eq $expectedValue) { throw "No se ha definido la lista de valores permitidos para esta política." }
      if ($null -eq $Value) { return $false }
      return (Test-PolicySubset -Current $Value -Expected $expectedValue)
    }
    "NotEmpty" {
      if ($null -eq $Value) { return $false }
      # A list (for example, a text saved as REG_MULTI_SZ) is not empty if any of its lines has text
      if ($Value -is [System.Array]) { return ((@($Value | ForEach-Object { "$_" }) -join '').Trim() -ne '') }
      return ($Value.ToString().Trim() -ne '')
    }
    Default {
      throw "Método de comparación '$($PolicyMeta.ComparisonMethod)' no soportado."
    }
  }
}

# Name kept for the registry callers and tests written before the comparison was shared with security policies
function Test-RegistryPolicyCompliance {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )
  return (Test-PolicyCompliance -PolicyMeta $PolicyMeta -Value $Value)
}

# Counts a policy whose original value is being restored, so that a restore that changes nothing does not ask for a restart
function Register-AppliedChange {
  if ($null -eq $script:Info) { return }
  if ($null -eq $script:Info.PSObject.Properties['AppliedChanges']) {
    $script:Info | Add-Member -NotePropertyName AppliedChanges -NotePropertyValue 0
  }
  $script:Info.AppliedChanges++
}

# Records whether restoring the policy would change anything (action RestorePending). Policies that already have the
# value of the backup are not planned: they are neither copied before the restore nor restored
function Set-PolicyRestorePending {
  param(
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyInfo,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter(Mandatory = $true)]
    [bool]$Pending,
    # The value differs from the backup, but the backup does not hold a value that can be restored
    [Parameter()]
    [switch]$Unavailable,
    [Parameter()]
    [string]$Reason = 'La copia de respaldo no contiene un valor que se pueda restaurar, por lo que se mantiene el valor actual.'
  )
  if ($Unavailable) {
    Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason $Reason
  }
  # Part of the policy could not be checked or restored (for example, an account or a user profile that no longer
  # exists) and was already reported as a manual action: the policy does not have the value of the backup
  $reported = @((Get-PropertyValue $script:Info 'ManualActions') | Where-Object { $_ -and $_.Group -eq $GroupName -and $_.Policy -eq $PolicyInfo.Name }).Count -gt 0
  $unrestorable = [bool]$Unavailable -or (-not $Pending -and $reported)
  $PolicyMeta | Add-Member -NotePropertyName RestorePending -NotePropertyValue ($Pending -and -not $Unavailable) -Force
  $PolicyMeta | Add-Member -NotePropertyName RestoreUnavailable -NotePropertyValue $unrestorable -Force
  if (-not $Pending -and -not $unrestorable) {
    Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política ya tiene el valor original. No se realizará ninguna acción."
  }
}
