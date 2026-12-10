###############################################################################
# Strict.ps1
# Helpers to read optional members under Set-StrictMode -Version Latest, which
# throws when a missing property of an object is read
###############################################################################

# True if an object (PSCustomObject, hashtable or other dictionary) has a member with that name
function Test-HasProperty {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$InputObject,
    [Parameter(Mandatory = $true)]
    [string]$Name
  )
  if ($null -eq $InputObject) { return $false }
  if ($InputObject -is [System.Collections.IDictionary]) { return $InputObject.Contains($Name) }
  return ($null -ne $InputObject.PSObject.Properties[$Name])
}

# Returns the value of a member of an object (PSCustomObject, hashtable or other dictionary), or $Default if the
# object does not have it
function Get-PropertyValue {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$InputObject,
    [Parameter(Mandatory = $true)]
    [string]$Name,
    [Parameter()]
    [AllowNull()]
    [object]$Default = $null
  )
  if (-not (Test-HasProperty -InputObject $InputObject -Name $Name)) { return $Default }
  # Assigned in each branch: assigning the result of an 'if' would unroll an array of one element
  if ($InputObject -is [System.Collections.IDictionary]) { $value = $InputObject[$Name] }
  else { $value = $InputObject.PSObject.Properties[$Name].Value }
  # Arrays are returned as they are (an array of one element is not unrolled into its element)
  if ($value -is [System.Array]) { return , $value }
  return $value
}
