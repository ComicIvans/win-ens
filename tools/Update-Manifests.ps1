###############################################################################
# Update-Manifests.ps1
# Rewrites the manifest of every profile (Profiles\<profile>\profile.manifest.json)
# from its current content: the groups and policies of the manifest, in its
# order, followed by the profile's own policies that it does not list yet. The
# Baseline is kept, and every manifest gets the same format (two spaces, UTF-8
# with BOM, CRLF). The tool never writes the manifests while it runs: run this
# after adding a policy to a profile folder, and commit the result.
# Usage: .\tools\Update-Manifests.ps1 [-ProfileName <name>]
###############################################################################
[CmdletBinding()]
param(
  # Only this profile (by default, every profile)
  [Parameter()]
  [string]$ProfileName
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\WinEns\Private\Catalog.ps1')

$profilesRoot = Get-ProfilesRootPath
$profiles = @(Get-ChildItem -LiteralPath $profilesRoot -Directory | Sort-Object Name)
if ($ProfileName) {
  $profiles = @($profiles | Where-Object { $_.Name -eq $ProfileName })
  if ($profiles.Count -eq 0) { throw "No existe el perfil '$ProfileName' en '$profilesRoot'." }
}

foreach ($profileDir in $profiles) {
  $result = Sync-ProfileManifestFile -ProfilePath $profileDir.FullName
  foreach ($policy in @($result.Unlisted)) {
    Write-Output "[$($profileDir.Name)] Añadida al manifest: $policy"
  }
  $missing = @((Get-ProfilePolicyList -ProfilePath $profileDir.FullName).Missing)
  foreach ($policy in $missing) {
    Write-Warning "[$($profileDir.Name)] La política '$policy' del manifest no existe ni en el perfil ni en el catálogo de políticas."
  }
  if ($result.Changed) {
    Write-Output "Actualizado: $($result.Path)"
  }
  else {
    Write-Output "Sin cambios: $($result.Path)"
  }
}
