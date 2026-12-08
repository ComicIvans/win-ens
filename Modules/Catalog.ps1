###############################################################################
# Catalog.ps1
# Shared policy catalog. Each policy is defined once, in
# Policies\<group>\<policy>.ps1, and each profile lists the policies it uses in
# its manifest (Profiles\<profile>\profile.manifest.json).
# A profile can replace a policy of the catalog (for example, with another
# expected value) with its own file in Profiles\<profile>\<group>\<policy>.ps1,
# and it can add policies of its own in the same way.
###############################################################################

# Same rule as Test-SafeName: names are used in paths and in backups
$Script:CatalogNamePattern = '\A[A-Za-z0-9_-]{1,128}\z'

function Test-CatalogName {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Name
  )
  return ($Name -is [string] -and $Name -cmatch $Script:CatalogNamePattern)
}

# Folder of the shared catalog, next to the Profiles folder
function Get-PolicyCatalogPath {
  return (Join-Path (Split-Path -Path $PSScriptRoot -Parent) 'Policies')
}

# Folder of the profiles
function Get-ProfilesRootPath {
  return (Join-Path (Split-Path -Path $PSScriptRoot -Parent) 'Profiles')
}

# Script that defines a policy for a profile: the profile's own file if it has one, otherwise the one of the catalog.
# Returns $null when neither exists or a name is not valid
function Resolve-PolicyScript {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter(Mandatory = $true)]
    [string]$PolicyName,
    [Parameter()]
    [string]$ProfilePath = (Join-Path (Get-ProfilesRootPath) $ProfileName),
    [Parameter()]
    [string]$CatalogPath = (Get-PolicyCatalogPath)
  )

  if (-not (Test-CatalogName $GroupName) -or -not (Test-CatalogName $PolicyName)) { return $null }
  $own = Join-Path $ProfilePath "$GroupName\$PolicyName.ps1"
  if (Test-Path -LiteralPath $own -PathType Leaf) {
    return [PSCustomObject]@{ Path = $own; Source = 'Profile' }
  }
  $shared = Join-Path $CatalogPath "$GroupName\$PolicyName.ps1"
  if (Test-Path -LiteralPath $shared -PathType Leaf) {
    return [PSCustomObject]@{ Path = $shared; Source = 'Catalog' }
  }
  return $null
}

# Whether a group exists for a profile: in the catalog or among the profile's own policies
function Test-PolicyGroup {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter()]
    [string]$ProfilePath = (Join-Path (Get-ProfilesRootPath) $ProfileName),
    [Parameter()]
    [string]$CatalogPath = (Get-PolicyCatalogPath)
  )

  if (-not (Test-CatalogName $GroupName)) { return $false }
  return ((Test-Path -LiteralPath (Join-Path $ProfilePath $GroupName) -PathType Container) -or
    (Test-Path -LiteralPath (Join-Path $CatalogPath $GroupName) -PathType Container))
}

# Policies of a profile, without changing anything:
# - the groups and policies of the manifest, in its order;
# - followed by the profile's own policies that the manifest does not list (alphabetically), so that a policy added
#   to a profile folder is not ignored.
# Returns:
#   [PSCustomObject] @{
#     Manifest = <manifest read from disk, or $null>
#     Listed   = @( @{ Name; Policies } )  # manifest order plus the profile's own policies, including missing ones
#     Groups   = @( @{ Name; Policies } )  # only the policies whose script exists (what is executed)
#     Missing  = @( 'Group/Policy' )       # listed in the manifest, but neither in the profile nor in the catalog
#     Scripts  = @( @{ Group; Policy; Path; Source } )  # script of each executed policy
#   }
function Get-ProfilePolicyList {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfilePath,
    [Parameter()]
    [string]$CatalogPath = (Get-PolicyCatalogPath)
  )

  $profileName = Split-Path -Path $ProfilePath -Leaf
  $manifestPath = Join-Path $ProfilePath 'profile.manifest.json'
  $manifest = $null
  if (Test-Path -LiteralPath $manifestPath -PathType Leaf) {
    $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
  }

  # Groups and policies in the order of the manifest
  $order = New-Object System.Collections.Generic.List[string]
  $listed = @{}
  foreach ($group in @(if ($manifest -and $manifest.Groups) { $manifest.Groups })) {
    $groupName = "$($group.Name)"
    if (-not $groupName) { continue }
    if (-not $listed.ContainsKey($groupName)) {
      $order.Add($groupName)
      $listed[$groupName] = New-Object System.Collections.Generic.List[string]
    }
    foreach ($policy in @($group.Policies)) {
      # -notcontains ignores case, like the file system and the dictionaries that store the policies
      if ($policy -and $listed[$groupName] -notcontains "$policy") { $listed[$groupName].Add("$policy") }
    }
  }

  # The profile's own policies that the manifest does not list
  if (Test-Path -LiteralPath $ProfilePath -PathType Container) {
    foreach ($dir in @(Get-ChildItem -LiteralPath $ProfilePath -Directory | Sort-Object Name)) {
      $files = @(Get-ChildItem -LiteralPath $dir.FullName -File -Filter '*.ps1' | Sort-Object Name)
      if ($files.Count -eq 0) { continue }
      if (-not $listed.ContainsKey($dir.Name)) {
        $order.Add($dir.Name)
        $listed[$dir.Name] = New-Object System.Collections.Generic.List[string]
      }
      foreach ($file in $files) {
        if ($listed[$dir.Name] -notcontains $file.BaseName) { $listed[$dir.Name].Add($file.BaseName) }
      }
    }
  }

  $listedGroups = New-Object System.Collections.Generic.List[object]
  $groups = New-Object System.Collections.Generic.List[object]
  $missing = New-Object System.Collections.Generic.List[string]
  $scripts = New-Object System.Collections.Generic.List[object]
  foreach ($groupName in $order) {
    $existing = New-Object System.Collections.Generic.List[string]
    foreach ($policyName in $listed[$groupName]) {
      $resolved = Resolve-PolicyScript -ProfileName $profileName -GroupName $groupName -PolicyName $policyName -ProfilePath $ProfilePath -CatalogPath $CatalogPath
      if ($resolved) {
        $existing.Add($policyName)
        $scripts.Add([PSCustomObject]@{ Group = $groupName; Policy = $policyName; Path = $resolved.Path; Source = $resolved.Source })
      }
      else {
        $missing.Add("$groupName/$policyName")
      }
    }
    $listedGroups.Add([PSCustomObject]@{ Name = $groupName; Policies = $listed[$groupName].ToArray() })
    if ($existing.Count -gt 0) {
      $groups.Add([PSCustomObject]@{ Name = $groupName; Policies = $existing.ToArray() })
    }
  }

  return [PSCustomObject]@{
    Manifest = $manifest
    Listed   = $listedGroups.ToArray()
    Groups   = $groups.ToArray()
    Missing  = $missing.ToArray()
    Scripts  = $scripts.ToArray()
  }
}
