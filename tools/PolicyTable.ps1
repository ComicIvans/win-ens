###############################################################################
# PolicyTable.ps1
# Builds docs/POLITICAS.md: the policies of the catalog, grouped by folder,
# with their ENS measure, their expected value and the profiles that apply
# them. The output does not depend on the computer, the regional settings or
# the version of PowerShell, so that a test can check that the committed file
# is up to date. Use Update-PolicyTable.ps1 to write it.
###############################################################################

# Function files of the module, dot-sourced on their own (they do not need the module to be loaded)
. (Join-Path $PSScriptRoot '..\Modules\WinEns\Private\Strict.ps1')
. (Join-Path $PSScriptRoot '..\Modules\WinEns\Private\Catalog.ps1')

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

# Expected value of a policy as shown in the table. A registry policy that needs its key (RequireExistingKey) says so.
# The optional members of the metadata are read with Get-PropertyValue, so that it also works under Set-StrictMode
function Get-PolicyTableExpected {
  param([Parameter(Mandatory = $true)][object]$Meta)
  $text = Get-PolicyTableExpectedText -Meta $Meta
  if ((Get-PropertyValue $Meta 'RequireExistingKey') -eq $true) { return "$text (solo si existe la clave)" }
  return $text
}

# Expected value of a policy as shown in the table, by its comparison method
function Get-PolicyTableExpectedText {
  param([Parameter(Mandatory = $true)][object]$Meta)
  if ((Get-PropertyValue $Meta 'Type') -eq 'Custom') { return 'Comprobación propia (ver el archivo)' }
  # Assigned before formatting it, so that an array (even an empty one) is formatted as a whole
  $expectedValue = Get-PropertyValue $Meta 'ExpectedValue'
  $expected = Format-PolicyTableValue $expectedValue
  switch (Get-PropertyValue $Meta 'ComparisonMethod') {
    'LessOrEqual' {
      $minimumValue = Get-PropertyValue $Meta 'MinimumValue'
      $min = if ($null -ne $minimumValue) { Format-PolicyTableValue $minimumValue } else { $null }
      if ($min) { return "entre ``$min`` y ``$expected``" }
      return "``$expected`` o menos"
    }
    'GreaterOrEqual' {
      $maximumValue = Get-PropertyValue $Meta 'MaximumValue'
      $max = if ($null -ne $maximumValue) { Format-PolicyTableValue $maximumValue } else { $null }
      if ($max) { return "entre ``$expected`` y ``$max``" }
      return "``$expected`` o más"
    }
    'AllowedValues' {
      $allowedValues = Get-PropertyValue $Meta 'AllowedValues'
      $allowed = @($allowedValues | ForEach-Object { "``$(Format-PolicyTableValue $_)``" })
      if ($allowed.Count -gt 1) { return "``$expected`` (se aceptan $($allowed -join ', '))" }
      return "``$expected``"
    }
    'NotEmpty' {
      # A long default text (the legal notice) is not repeated in the table
      if (([string]$expected).Length -gt 40) { return 'Cualquier texto no vacío (si no hay ninguno, se escribe uno genérico)' }
      return "Cualquier texto no vacío (si no hay ninguno, ``$expected``)"
    }
    'AuditSetting' {
      $auditTexts = @{ NoAuditing = 'Sin auditoría'; Success = 'Aciertos'; Failure = 'Errores'; SuccessAndFailure = 'Aciertos y errores' }
      if ($auditTexts.ContainsKey("$expected")) { return $auditTexts["$expected"] }
      return "``$expected``"
    }
    'Absent' {
      $kindText = switch ("$(Get-PropertyValue $Meta 'Kind')") {
        'AppxPackage' { 'Ninguna aplicación' }
        'Capability' { 'Ninguna capacidad' }
        default { 'Ningún componente' }
      }
      return "$kindText que coincida con ``$(Get-PropertyValue $Meta 'Pattern')``"
    }
    'KeepOnly' {
      $kept = @($expectedValue | ForEach-Object { "``$(Format-PolicyTableValue $_)``" })
      if ($kept.Count -eq 0) { return 'Ninguna característica opcional habilitada' }
      return "Solo habilitadas: $($kept -join ', ')"
    }
    'SecurityDescriptor' {
      $modeText = switch ("$(Get-PropertyValue $Meta 'Mode')") {
        '0' { 'se propaga a los elementos que contiene' }
        '1' { 'reemplaza los permisos de los elementos que contiene' }
        '2' { 'no permite reemplazar sus permisos' }
        default { $null }
      }
      $pathText = "Permisos de ``$(Get-PropertyValue $Meta 'Path')``: ``$expected``"
      if ($modeText) { return "$pathText ($modeText)" }
      return $pathText
    }
    default {
      if ((Get-PropertyValue $Meta 'Type') -eq 'Service') { return "Inicio ``$expected``" }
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
    $manifest = $lists[$name].Manifest
    $baseline = Get-PropertyValue $manifest 'Baseline'
    # A profile of a previous guide is marked next to its guide
    $guide = "$(Get-PropertyValue $baseline 'Guide')"
    if ((Get-PropertyValue $manifest 'Legacy') -eq $true) { $guide = "$guide (heredado)".Trim() }
    [void]$sb.Append("| $name | $guide | $(Get-PropertyValue $baseline 'Category') | $(Get-PropertyValue $baseline 'Information') | $(@($lists[$name].Scripts).Count) |$nl")
  }
  [void]$sb.Append($nl)

  [string[]]$groups = @(Get-ChildItem -LiteralPath $catalogPath -Directory | ForEach-Object { $_.Name })
  [System.Array]::Sort($groups, [System.StringComparer]::Ordinal)
  foreach ($group in $groups) {
    # Files of the group (.psd1 data policies and .ps1 Custom policies) by policy name. Get-PolicyFiles throws if a
    # policy is defined by both files
    $files = @{}
    $groupFiles = Get-PolicyFiles -FolderPath (Join-Path $catalogPath $group)
    foreach ($file in $groupFiles) { $files[$file.BaseName] = $file.FullName }
    [string[]]$policies = @($files.Keys)
    [System.Array]::Sort($policies, [System.StringComparer]::Ordinal)
    [void]$sb.Append("## $group$nl$nl")
    [void]$sb.Append("| Política | Descripción | Medida ENS | Valor esperado | $($profileNames -join ' | ') |$nl")
    [void]$sb.Append("|---|---|---|---|$(@($profileNames | ForEach-Object { ':---:' }) -join '|')|$nl")
    $notes = New-Object System.Collections.Generic.List[string]
    foreach ($policy in $policies) {
      # Read with the default configuration (no config.json): the legal notice shows its generic text
      $meta = Import-PolicyDefinition -Path $files[$policy]
      $marks = foreach ($name in $profileNames) {
        $found = @($lists[$name].Scripts | Where-Object { $_.Group -eq $group -and $_.Policy -eq $policy })
        $resolved = if ($found.Count -gt 0) { $found[0] } else { $null }
        if (-not $resolved) { '' }
        elseif ($resolved.Source -eq 'Profile') {
          $own = Import-PolicyDefinition -Path $resolved.Path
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
      @($lists[$name].Scripts | Where-Object { $_.Source -eq 'Profile' -and -not (Find-PolicyFile -FolderPath (Join-Path $catalogPath $_.Group) -PolicyName $_.Policy) } |
        ForEach-Object { "- $($name): ``$($_.Group)/$($_.Policy)``" })
    })
  [System.Array]::Sort($own, [System.StringComparer]::Ordinal)
  if ($own.Count -gt 0) {
    [void]$sb.Append("## Políticas propias de un perfil$nl$nl$(@($own) -join $nl)$nl$nl")
  }

  return $sb.ToString().TrimEnd("`n") + $nl
}
