###############################################################################
# Manifest.ps1
# Profile manifest management
###############################################################################

# The policies are resolved through the shared catalog
. "$PSScriptRoot\Catalog.ps1"

# Function to get the manifest for a given profile.
# - The manifest lists the groups and policies of the profile, in the order in which they are executed. The policies
#   are taken from the profile's own folder or, if it does not have them, from the shared catalog (Policies).
# - The profile's own policies that the manifest does not list are appended at the end (alphabetically), and
#   written to the manifest.
# - Policies listed in the manifest that exist neither in the profile nor in the catalog are not executed: a warning
#   is shown, but they are kept in the manifest, which is the list of policies the profile requires.
#
# Returns:
#   [PSCustomObject] @{
#     Name     = <ProfileName>
#     Baseline = @{ Guide; Category; Information } (kept as it is in the manifest: the guide the profile follows)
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
  }
  $manifestPath = Join-Path $profilePath 'profile.manifest.json'

  try {
    $list = Get-ProfilePolicyList -ProfilePath $profilePath
  }
  catch {
    Exit-WithError -Message "No se ha podido leer el archivo de manifest de '$ProfileName'. $_"
  }
  $manifest = $list.Manifest

  foreach ($missing in $list.Missing) {
    Show-Warning "[$ProfileName] La política '$missing' del manifest no existe ni en el perfil ni en el catálogo de políticas, por lo que no se ejecutará."
  }

  # Persist the manifest when its content changed (the profile has policies of its own that it did not list), as
  # UTF-8 with BOM (Windows PowerShell 5.1 needs it to read the accents of the Baseline). Each version of PowerShell
  # formats the JSON differently, so the content is compared
  $saved = [ordered]@{ Name = $(if ($manifest -and $manifest.Name) { $manifest.Name } else { $ProfileName }) }
  if ($manifest -and $manifest.Baseline) { $saved.Baseline = $manifest.Baseline }
  $saved.Groups = @($list.Listed)
  try {
    $previous = if ($manifest) { [PSCustomObject]@{ Name = $manifest.Name; Baseline = $manifest.Baseline; Groups = @($manifest.Groups | ForEach-Object { [PSCustomObject]@{ Name = $_.Name; Policies = @($_.Policies) } }) } } else { $null }
    $current = [PSCustomObject]@{ Name = $saved.Name; Baseline = $(if ($saved.Contains('Baseline')) { $saved.Baseline } else { $null }); Groups = @($list.Listed) }
    $changed = $null -eq $previous -or (($previous | ConvertTo-Json -Depth 10 -Compress) -ne ($current | ConvertTo-Json -Depth 10 -Compress))
    if ($changed) {
      $json = [PSCustomObject]$saved | ConvertTo-Json -Depth 10
      [System.IO.File]::WriteAllText($manifestPath, $json, [System.Text.UTF8Encoding]::new($true))
    }
  }
  catch {
    Exit-WithError -Message "No se ha podido guardar el archivo de manifest de '$ProfileName'. $_"
  }

  # Manifest used for the execution: only the policies that can be executed
  $updatedManifest = [ordered]@{ Name = $ProfileName }
  # The guide the profile follows is kept as it is
  if ($manifest -and $manifest.Baseline) { $updatedManifest.Baseline = $manifest.Baseline }
  $updatedManifest.Groups = @($list.Groups)
  # A Test or a Set of a profile with missing policies would leave them out of the result and of the evidence
  $updatedManifest.Missing = @($list.Missing)

  Show-Info -Message "Manifest sincronizado para el perfil '$ProfileName'." -NoConsole
  return [PSCustomObject]$updatedManifest
}
