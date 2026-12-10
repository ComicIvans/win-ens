###############################################################################
# Manifest.ps1
# Profile manifest management. The manifests are only read at runtime: they are
# written by tools\Update-Manifests.ps1 (Sync-ProfileManifestFile, Catalog.ps1)
###############################################################################

# Function to get the manifest for a given profile.
# - The manifest lists the groups and policies of the profile, in the order in which they are executed. The policies
#   are taken from the profile's own folder or, if it does not have them, from the shared catalog (Policies), as a
#   .psd1 or a .ps1 file (Catalog.ps1).
# - The profile's own policies that the manifest does not list are appended at the end (alphabetically) and executed,
#   with a warning: the manifest is not written at runtime (run tools\Update-Manifests.ps1 to add them).
# - Policies listed in the manifest that exist neither in the profile nor in the catalog are not executed: a warning
#   is shown, and they are returned in Missing (the manifest is the list of policies the profile requires).
#
# Returns:
#   [PSCustomObject] @{
#     Name     = <ProfileName>
#     Baseline = @{ Guide; Category; Information } (kept as it is in the manifest: the guide the profile follows)
#     Legacy   = $true (only when the manifest marks the profile as a profile of a previous guide)
#     Notice   = <text shown when the profile is selected> (only when the manifest has it)
#     Groups   = @(
#       @{ Name = <GroupName>; Policies = @(<PolicyBaseName>...) }, ...   (only policies that can be executed)
#     )
#     Missing  = @('<GroupName>/<PolicyBaseName>', ...)   (policies of the manifest that do not exist)
#   }
function Get-ProfileManifest {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName
  )

  Show-Info -Message "Obteniendo el manifest para el perfil '$ProfileName'..." -NoConsole

  # Build profile and manifest paths relative to this module
  $profilesRootPath = (Resolve-Path -Path (Get-ProfilesRootPath)).Path
  $profilePath = Join-Path $profilesRootPath $ProfileName
  if (-not (Test-Path -LiteralPath $profilePath -PathType Container)) {
    Exit-WithError -Message "No se ha encontrado la carpeta del perfil '$ProfileName' en '$profilesRootPath'."
    # Exit-WithError returns when errors are not fatal: there is nothing to execute
    return [PSCustomObject]@{ Name = $ProfileName; Groups = @(); Missing = @() }
  }

  $list = $null
  try {
    $list = Get-ProfilePolicyList -ProfilePath $profilePath
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Exit-WithError -Message "No se ha podido leer el archivo de manifest de '$ProfileName'. $_"
  }
  # Exit-WithError returns when errors are not fatal: there is nothing to execute
  if ($null -eq $list) {
    return [PSCustomObject]@{ Name = $ProfileName; Groups = @(); Missing = @() }
  }
  $manifestBaseline = Get-PropertyValue $list.Manifest 'Baseline'

  foreach ($missing in $list.Missing) {
    Show-Warning "[$ProfileName] La política '$missing' del manifest no existe ni en el perfil ni en el catálogo de políticas, por lo que no se ejecutará."
  }

  # The profile's own policies that the manifest does not list are executed, but the manifest is not changed
  # Assigned before @(): the function returns the list as one object
  $unlistedList = Get-ProfileUnlistedPolicy -List $list
  $unlisted = @($unlistedList)
  if ($unlisted.Count -gt 0) {
    Show-Warning "[$ProfileName] El manifest del perfil no incluye $($unlisted.Count) política(s) propias del perfil ($($unlisted -join ', ')). Se ejecutarán igualmente; para añadirlas al manifest, ejecuta tools\Update-Manifests.ps1."
  }

  # Manifest used for the execution: only the policies that can be executed
  $updatedManifest = [ordered]@{ Name = $ProfileName }
  # The guide the profile follows is kept as it is, and so are the legacy mark and the notice of the profile
  if ($manifestBaseline) { $updatedManifest.Baseline = $manifestBaseline }
  if ((Get-PropertyValue $list.Manifest 'Legacy') -eq $true) { $updatedManifest.Legacy = $true }
  $manifestNotice = Get-PropertyValue $list.Manifest 'Notice'
  if ($manifestNotice -is [string] -and $manifestNotice.Trim()) { $updatedManifest.Notice = $manifestNotice.Trim() }
  $updatedManifest.Groups = @($list.Groups)
  # A Test or a Set of a profile with missing policies would leave them out of the result and of the evidence
  $updatedManifest.Missing = @($list.Missing)

  Show-Info -Message "Manifest leído para el perfil '$ProfileName'." -NoConsole
  return [PSCustomObject]$updatedManifest
}

# Header of the manifest of a profile: @{ Baseline = @{ Guide; Category; Information; Edition } or $null; Legacy (bool:
# a profile of a previous guide); Notice (text shown when the profile is selected, empty when it has none) }, or $null
# when the profile or its manifest does not exist or cannot be read. It never shows nor logs anything, so that the menu
# can use it for every profile
function Get-ProfileManifestHeader {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName
  )
  if (-not (Test-SafeName $ProfileName)) { return $null }
  try {
    $manifestPath = Join-Path (Join-Path (Get-ProfilesRootPath) $ProfileName) 'profile.manifest.json'
    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) { return $null }
    $manifest = [System.IO.File]::ReadAllText($manifestPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
    $baseline = Get-PropertyValue $manifest 'Baseline'
    $notice = Get-PropertyValue $manifest 'Notice'
    return [PSCustomObject]@{
      Baseline = $(if ($baseline -isnot [System.Management.Automation.PSCustomObject] -and $baseline -isnot [System.Collections.IDictionary]) { $null } else {
          [PSCustomObject]@{
            Guide       = "$(Get-PropertyValue $baseline 'Guide')"
            Category    = "$(Get-PropertyValue $baseline 'Category')"
            Information = "$(Get-PropertyValue $baseline 'Information')"
            Edition     = "$(Get-PropertyValue $baseline 'Edition')"
          }
        })
      Legacy   = ((Get-PropertyValue $manifest 'Legacy') -eq $true)
      Notice   = $(if ($notice -is [string]) { $notice.Trim() } else { '' })
    }
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    return $null
  }
}

# Returns the guide, category and information that a profile follows (the Baseline of its manifest:
# @{ Guide; Category; Information; Edition }, Edition empty when the manifest does not have it), or $null when the
# profile or its manifest does not exist, cannot be read or has no Baseline. It never shows nor logs anything, so that
# the menu can list it next to each profile
function Get-ProfileBaseline {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName
  )
  $header = Get-ProfileManifestHeader -ProfileName $ProfileName
  if ($null -eq $header) { return $null }
  return $header.Baseline
}

# Whether a profile is marked as a profile of a previous guide (Legacy in its manifest). $false when it cannot be read
function Test-ProfileLegacy {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName
  )
  $header = Get-ProfileManifestHeader -ProfileName $ProfileName
  return ($null -ne $header -and [bool]$header.Legacy)
}
