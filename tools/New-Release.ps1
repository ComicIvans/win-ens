###############################################################################
# New-Release.ps1
# Builds the release package of the current commit: dist\win-ens-<version>.zip
# and its SHA-256 hash (dist\win-ens-<version>.zip.sha256).
# The package is made with "git archive", so it only contains files tracked by
# git (never config.json, Backups, Logs or other local files), with CRLF line
# endings, and without the files marked "export-ignore" in .gitattributes.
# It does not create tags or publish anything; see CONTRIBUTING.md.
# Usage: .\tools\New-Release.ps1
###############################################################################
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path -Path $PSScriptRoot -Parent

Push-Location -LiteralPath $root
try {
  if (-not (Get-Command -Name git -ErrorAction SilentlyContinue)) { throw 'Se necesita git para crear el paquete.' }

  # The package is made from the last commit, so there can be no changes outside it, not even new files
  $status = @(git status --porcelain)
  if ($LASTEXITCODE -ne 0) { throw 'No se ha podido leer el estado del repositorio.' }
  if ($status.Count -gt 0) { throw 'Hay cambios sin confirmar o archivos nuevos sin añadir. Haz un commit (o bórralos) antes de crear el paquete.' }

  # The version and the changelog are read from the commit that is archived
  $versionFile = (git show HEAD:Modules/WinEns/Private/Version.ps1) -join "`n"
  if ($LASTEXITCODE -ne 0) { throw 'El último commit no contiene Modules/WinEns/Private/Version.ps1.' }
  $match = [regex]::Match($versionFile, "return\s+'(\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?)'")
  if (-not $match.Success) { throw 'No se ha encontrado la versión en Modules/WinEns/Private/Version.ps1.' }
  $version = $match.Groups[1].Value
  $changelog = (git show HEAD:CHANGELOG.md) -join "`n"
  if ($LASTEXITCODE -ne 0) { throw 'El último commit no contiene CHANGELOG.md.' }
  # The entry of the version must have its publication date
  if ($changelog -notmatch ('(?m)^## \[' + [regex]::Escape($version) + '\] - \d{4}-\d{2}-\d{2}')) {
    throw "CHANGELOG.md no tiene una entrada con fecha (## [$version] - AAAA-MM-DD) para la versión $version."
  }

  $dist = Join-Path $root 'dist'
  if (-not (Test-Path -LiteralPath $dist -PathType Container)) { New-Item -ItemType Directory -Path $dist | Out-Null }
  $zip = Join-Path $dist "win-ens-$version.zip"
  if (Test-Path -LiteralPath $zip) { throw "Ya existe $zip. Bórralo o cambia la versión." }

  git archive --format=zip --prefix="win-ens-$version/" --output="$zip" HEAD
  if ($LASTEXITCODE -ne 0) { throw 'git archive ha fallado.' }

  # Same format as sha256sum, so that it can be checked with "sha256sum -c" or Get-FileHash
  $hash = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLowerInvariant()
  [System.IO.File]::WriteAllText("$zip.sha256", "$hash  win-ens-$version.zip`n", [System.Text.UTF8Encoding]::new($false))
  Write-Output "Paquete: $zip"
  Write-Output "SHA-256: $hash"
}
finally {
  Pop-Location
}
