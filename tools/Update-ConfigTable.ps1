###############################################################################
# Update-ConfigTable.ps1
# Regenerates the configuration table of README.md from the schema of the
# configuration (Modules/WinEns/Private/ConfigSchema.ps1). It only changes the
# text between the markers <!-- config-table:start --> and
# <!-- config-table:end -->; the first time, it adds the markers around the
# current table of the "Configuración" section. Run it after adding, removing
# or changing a configuration key, and commit the result.
# Usage: .\tools\Update-ConfigTable.ps1
###############################################################################
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

# Function file of the module, dot-sourced on its own (it does not need the module to be loaded)
. (Join-Path $PSScriptRoot '..\Modules\WinEns\Private\ConfigSchema.ps1')

$root = Split-Path -Path $PSScriptRoot -Parent
$path = Join-Path $root 'README.md'
$startMarker = '<!-- config-table:start -->'
$endMarker = '<!-- config-table:end -->'

# The encoding (with or without BOM) and the line ending of the README are kept
$bytes = [System.IO.File]::ReadAllBytes($path)
$hasBom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
$text = [System.Text.Encoding]::UTF8.GetString($bytes)
if ($hasBom) { $text = $text.Substring(1) }
$newLine = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
$table = (Get-ConfigTableMarkdown).Replace("`n", $newLine)
$block = $startMarker + $newLine + $table + $endMarker

$startCount = ([regex]::Matches($text, [regex]::Escape($startMarker))).Count
$endCount = ([regex]::Matches($text, [regex]::Escape($endMarker))).Count
if ($startCount -eq 1 -and $endCount -eq 1) {
  $pattern = '(?s)' + [regex]::Escape($startMarker) + '.*?' + [regex]::Escape($endMarker)
}
elseif ($startCount -eq 0 -and $endCount -eq 0) {
  # First run: the current table of the "Configuración" section (from its header row to the last row) is wrapped
  $section = [regex]::Match($text, '(?ms)^## Configuración\b.*?(?=^## |\z)')
  if (-not $section.Success) { throw "No se ha encontrado la sección '## Configuración' en $path." }
  # [^\r\n] instead of '.', which would take the CR of a CRLF line ending
  $tableMatch = [regex]::Match($section.Value, '(?m)^\| Clave \| Por defecto \| Descripción \|[^\r\n]*(?:\r?\n\|[^\r\n]*)*')
  if (-not $tableMatch.Success) { throw "No se ha encontrado la tabla de configuración en la sección '## Configuración' de $path." }
  $text = $text.Substring(0, $section.Index + $tableMatch.Index) + $startMarker + $newLine + $tableMatch.Value + $newLine + $endMarker + $text.Substring($section.Index + $tableMatch.Index + $tableMatch.Length)
  $pattern = '(?s)' + [regex]::Escape($startMarker) + '.*?' + [regex]::Escape($endMarker)
}
else {
  throw "README.md debe contener una sola vez los marcadores '$startMarker' y '$endMarker'."
}

# Replaced by position (not with -replace), so that '$' in the table is not read as a substitution
$current = [regex]::Match($text, $pattern)
$updated = $text.Substring(0, $current.Index) + $block + $text.Substring($current.Index + $current.Length)
if ($updated -ceq [System.Text.Encoding]::UTF8.GetString($bytes).TrimStart([char]0xFEFF)) {
  Write-Output "Sin cambios: $path"
  return
}
[System.IO.File]::WriteAllText($path, $updated, [System.Text.UTF8Encoding]::new($hasBom))
Write-Output "Actualizado: $path"
