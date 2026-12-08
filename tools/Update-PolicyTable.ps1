###############################################################################
# Update-PolicyTable.ps1
# Regenerates docs/POLITICAS.md from the catalog and the profiles. Run it after
# adding, removing or changing a policy, and commit the result.
# Usage: .\tools\Update-PolicyTable.ps1
###############################################################################
[CmdletBinding()]
param()

. (Join-Path $PSScriptRoot 'PolicyTable.ps1')

$root = Split-Path -Path $PSScriptRoot -Parent
$docs = Join-Path $root 'docs'
if (-not (Test-Path -LiteralPath $docs -PathType Container)) { New-Item -ItemType Directory -Path $docs | Out-Null }
$path = Join-Path $docs 'POLITICAS.md'
# UTF-8 without BOM and CRLF, as the rest of the documentation
$text = (Get-PolicyTableMarkdown -RootPath $root).Replace("`n", "`r`n")
[System.IO.File]::WriteAllText($path, $text, [System.Text.UTF8Encoding]::new($false))
Write-Output "Actualizado: $path"
