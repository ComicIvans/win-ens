###############################################################################
# PolicyTable.ps1
# Builds docs/POLITICAS.md: the policies of the catalog, grouped by folder,
# with their ENS measure, their expected value and the profiles that apply
# them. The output does not depend on the computer, the regional settings or
# the version of PowerShell, so that a test can check that the committed file
# is up to date. Use Update-PolicyTable.ps1 to write it.
###############################################################################

. (Join-Path $PSScriptRoot '..\Modules\Catalog.ps1')

# Loads the $PolicyMeta of a policy file in a child scope, with the default configuration (no legal notice set)
function Get-PolicyTableMeta {
  param([Parameter(Mandatory = $true)][string]$Path)
  $previous = Get-Variable -Name Config -Scope Global -ValueOnly -ErrorAction SilentlyContinue
  try {
    $Global:Config = [PSCustomObject]@{ LegalNoticeCaption = ''; LegalNoticeText = ''; EnforceMinimumPolicyValues = $false }
    return (& { param($File) $PolicyMeta = $null; . $File; $PolicyMeta } $Path)
  }
  finally {
    $Global:Config = $previous
  }
}

# Text of a value, the same in every version of PowerShell and regional settings
function Format-PolicyTableValue {
  param([Parameter()][AllowNull()][object]$Value)
  if ($null -eq $Value) { return $null }
  if ($Value -is [string]) { return $Value }
  if ($Value -is [System.Collections.IEnumerable]) {
    $items = @($Value | ForEach-Object { Format-PolicyTableValue $_ })
    if ($items.Count -eq 0) { return '(ninguno)' }
    return ($items -join ', ')
  }
  if ($Value -is [System.IFormattable]) { return $Value.ToString($null, [System.Globalization.CultureInfo]::InvariantCulture) }
  return "$Value"
}

# Expected value of a policy as shown in the table
function Get-PolicyTableExpected {
  param([Parameter(Mandatory = $true)][object]$Meta)
  if ($Meta.Type -eq 'Custom') { return 'Comprobación propia (ver el archivo)' }
  $expected = Format-PolicyTableValue $Meta.ExpectedValue
  switch ($Meta.ComparisonMethod) {
    'LessOrEqual' {
      $min = if ($null -ne $Meta.MinimumValue) { Format-PolicyTableValue $Meta.MinimumValue } else { $null }
      if ($min) { return "entre ``$min`` y ``$expected``" }
      return "``$expected`` o menos"
    }
    'GreaterOrEqual' {
      $max = if ($null -ne $Meta.MaximumValue) { Format-PolicyTableValue $Meta.MaximumValue } else { $null }
      if ($max) { return "entre ``$expected`` y ``$max``" }
      return "``$expected`` o más"
    }
    'AllowedValues' {
      $allowed = @($Meta.AllowedValues | ForEach-Object { "``$(Format-PolicyTableValue $_)``" })
      if ($allowed.Count -gt 1) { return "``$expected`` (se aceptan $($allowed -join ', '))" }
      return "``$expected``"
    }
    'NotEmpty' {
      # A long default text (the legal notice) is not repeated in the table
      if ($expected.Length -gt 40) { return 'Cualquier texto no vacío (si no hay ninguno, se escribe uno genérico)' }
      return "Cualquier texto no vacío (si no hay ninguno, ``$expected``)"
    }
    default {
      if ($Meta.Type -eq 'Service') { return "Inicio ``$expected``" }
      return "``$expected``"
    }
  }
}

# Escapes the text of a table cell
function ConvertTo-PolicyTableCell {
  param([Parameter()][AllowNull()][string]$Text)
  if (-not $Text) { return '' }
  return $Text.Replace('|', '\|').Replace("`r", ' ').Replace("`n", ' ')
}

function Get-PolicyTableMarkdown {
  param(
    [Parameter()]
    [string]$RootPath = (Split-Path -Path $PSScriptRoot -Parent)
  )

  $catalogPath = Join-Path $RootPath 'Policies'
  $profilesPath = Join-Path $RootPath 'Profiles'
  [string[]]$profileNames = @(Get-ChildItem -LiteralPath $profilesPath -Directory | ForEach-Object { $_.Name })
  [System.Array]::Sort($profileNames, [System.StringComparer]::Ordinal)

  # Policies each profile executes, and the file that defines each one
  $lists = @{}
  foreach ($name in $profileNames) {
    $lists[$name] = Get-ProfilePolicyList -ProfilePath (Join-Path $profilesPath $name) -CatalogPath $catalogPath
  }

  $nl = "`n"
  $sb = New-Object System.Text.StringBuilder
  [void]$sb.Append("# Políticas por perfil$nl$nl")
  [void]$sb.Append("> Documento generado con ``tools/Update-PolicyTable.ps1`` a partir del catálogo (``Policies/``) y de los perfiles (``Profiles/``). No lo edites a mano: los tests comprueban que está al día.$nl$nl")
  [void]$sb.Append("Cada política se define una vez en el catálogo. La columna de cada perfil indica si la aplica. El valor esperado es el del catálogo; si un perfil lo sustituye por su propio archivo, se indica debajo de la tabla del grupo. Las carpetas siguen la numeración heredada de CLARA, y la medida del ENS es la del anexo II del RD 311/2022 (ver [Medidas del ENS](../README.md#medidas-del-ens)).$nl$nl")

  [void]$sb.Append("| Perfil | Guía | Categoría | Información | Políticas |$nl|---|---|---|---|---:|$nl")
  foreach ($name in $profileNames) {
    $baseline = $lists[$name].Manifest.Baseline
    [void]$sb.Append("| $name | $($baseline.Guide) | $($baseline.Category) | $($baseline.Information) | $(@($lists[$name].Scripts).Count) |$nl")
  }
  [void]$sb.Append($nl)

  [string[]]$groups = @(Get-ChildItem -LiteralPath $catalogPath -Directory | ForEach-Object { $_.Name })
  [System.Array]::Sort($groups, [System.StringComparer]::Ordinal)
  foreach ($group in $groups) {
    [string[]]$policies = @(Get-ChildItem -LiteralPath (Join-Path $catalogPath $group) -File -Filter '*.ps1' | ForEach-Object { $_.BaseName })
    [System.Array]::Sort($policies, [System.StringComparer]::Ordinal)
    [void]$sb.Append("## $group$nl$nl")
    [void]$sb.Append("| Política | Descripción | Medida ENS | Valor esperado | $($profileNames -join ' | ') |$nl")
    [void]$sb.Append("|---|---|---|---|$(@($profileNames | ForEach-Object { ':---:' }) -join '|')|$nl")
    $notes = New-Object System.Collections.Generic.List[string]
    foreach ($policy in $policies) {
      $meta = Get-PolicyTableMeta -Path (Join-Path $catalogPath "$group\$policy.ps1")
      $marks = foreach ($name in $profileNames) {
        $script = @($lists[$name].Scripts | Where-Object { $_.Group -eq $group -and $_.Policy -eq $policy })[0]
        if (-not $script) { '' }
        elseif ($script.Source -eq 'Profile') {
          $own = Get-PolicyTableMeta -Path $script.Path
          $notes.Add("- ``$policy``: el perfil $name usa su propio archivo, con el valor esperado $(Get-PolicyTableExpected -Meta $own).")
          'Sí (propio)'
        }
        else { 'Sí' }
      }
      $cells = @("``$policy``", (ConvertTo-PolicyTableCell $meta.Description), "$($meta.EnsMeasure)", (ConvertTo-PolicyTableCell (Get-PolicyTableExpected -Meta $meta))) + @($marks)
      [void]$sb.Append("| $($cells -join ' | ') |$nl")
    }
    [void]$sb.Append($nl)
    if ($notes.Count -gt 0) {
      [void]$sb.Append("$($notes -join $nl)$nl$nl")
    }
  }

  # Policies that only a profile defines
  [string[]]$own = @(foreach ($name in $profileNames) {
      @($lists[$name].Scripts | Where-Object { $_.Source -eq 'Profile' -and -not (Test-Path -LiteralPath (Join-Path $catalogPath "$($_.Group)\$($_.Policy).ps1")) } |
        ForEach-Object { "- $($name): ``$($_.Group)/$($_.Policy)``" })
    })
  [System.Array]::Sort($own, [System.StringComparer]::Ordinal)
  if ($own.Count -gt 0) {
    [void]$sb.Append("## Políticas propias de un perfil$nl$nl$(@($own) -join $nl)$nl$nl")
  }

  return $sb.ToString().TrimEnd("`n") + $nl
}
