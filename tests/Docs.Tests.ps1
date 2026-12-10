###############################################################################
# Docs.Tests.ps1
# Pester 5+ tests that keep the documentation in step with the code: the
# generated policy table is up to date, every configuration key is documented
# (the configuration table of the README is generated from the schema of
# ConfigSchema.ps1 and must match it exactly) and the version of the tool has an
# entry in the changelog.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeAll {
  $Script:RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
  function Read-Text([string]$Path) {
    return [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8).TrimStart([char]0xFEFF).Replace("`r`n", "`n")
  }
}

Describe 'Documentation' {
  It 'has an up-to-date policy table (run tools\Update-PolicyTable.ps1 if this fails)' {
    . (Join-Path $Script:RepoRoot 'tools\PolicyTable.ps1')
    $expected = Get-PolicyTableMarkdown -RootPath $Script:RepoRoot
    Read-Text (Join-Path $Script:RepoRoot 'docs\POLITICAS.md') | Should -BeExactly $expected
  }

  It 'documents every key of config.json in the README' {
    . (Join-Path $Script:RepoRoot 'Modules\WinEns\Private\ConfigSchema.ps1')
    $ConfigTemplate = Get-ConfigTemplate
    $readme = Read-Text (Join-Path $Script:RepoRoot 'README.md')
    $section = [regex]::Match($readme, '(?ms)^## Configuración\b.*?(?=^## )').Value
    $section | Should -Not -BeNullOrEmpty
    $missing = $ConfigTemplate.PSObject.Properties.Name | Where-Object { $section -notmatch ('`' + [regex]::Escape($_) + '`') }
    $missing | Should -BeNullOrEmpty
  }

  It 'has an up-to-date configuration table in the README (run tools\Update-ConfigTable.ps1 if this fails)' {
    . (Join-Path $Script:RepoRoot 'Modules\WinEns\Private\ConfigSchema.ps1')
    $readme = Read-Text (Join-Path $Script:RepoRoot 'README.md')
    $match = [regex]::Match($readme, '(?s)<!-- config-table:start -->\n(.*?)<!-- config-table:end -->')
    $match.Success | Should -BeTrue
    $match.Groups[1].Value | Should -BeExactly (Get-ConfigTableMarkdown)
    # The table is inside the "Configuración" section
    [regex]::Match($readme, '(?ms)^## Configuración\b.*?(?=^## )').Value | Should -Match '<!-- config-table:start -->'
  }

  It 'describes every key of the configuration schema' {
    . (Join-Path $Script:RepoRoot 'Modules\WinEns\Private\ConfigSchema.ps1')
    $schema = @(Get-ConfigSchema)
    $schema.Count | Should -BeGreaterThan 0
    @($schema | Where-Object { [string]::IsNullOrWhiteSpace($_.Description) }).Count | Should -Be 0
    @($schema.Name | Select-Object -Unique).Count | Should -Be $schema.Count
    # A '|' would break the Markdown table (Get-ConfigTableMarkdown escapes it, but the descriptions do not need it)
    @($schema | Where-Object { $_.Description.Contains('|') }).Count | Should -Be 0
  }

  It 'has an entry in the changelog for the version of the tool' {
    . (Join-Path $Script:RepoRoot 'Modules\WinEns\Private\Version.ps1')
    $version = Get-WinEnsVersion
    $version | Should -Match '\A\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?\z'
    Read-Text (Join-Path $Script:RepoRoot 'CHANGELOG.md') | Should -Match ('(?m)^## \[' + [regex]::Escape($version) + '\]')
  }

  It 'describes the expected value of the policy types added in 3.0.0 in the policy table (<Case>)' -ForEach @(
    @{ Case = 'audit subcategory'; Meta = @{ Type = 'AuditSubcategory'; ComparisonMethod = 'AuditSetting'; ExpectedValue = 'SuccessAndFailure' }; Text = 'Aciertos y errores' }
    @{ Case = 'apps'; Meta = @{ Type = 'WindowsComponent'; Kind = 'AppxPackage'; Pattern = 'Microsoft.BingNews*'; ComparisonMethod = 'Absent'; ExpectedValue = 'Absent' }; Text = 'Ninguna aplicación que coincida con `Microsoft.BingNews*`' }
    @{ Case = 'optional features'; Meta = @{ Type = 'WindowsComponent'; Kind = 'OptionalFeature'; ComparisonMethod = 'KeepOnly'; ExpectedValue = @('NetFx4-AdvSrvs', 'SearchEngine-Client-Package') }; Text = 'Solo habilitadas: `NetFx4-AdvSrvs`, `SearchEngine-Client-Package`' }
    @{ Case = 'file ACL'; Meta = @{ Type = 'FileSecurity'; Path = '%SystemRoot%\System32\at.exe'; Mode = 2; ComparisonMethod = 'SecurityDescriptor'; ExpectedValue = 'D:PAR(A;;FA;;;SY)' }; Text = 'Permisos de `%SystemRoot%\System32\at.exe`: `D:PAR(A;;FA;;;SY)` (no permite reemplazar sus permisos)' }
    @{ Case = 'registry value that needs its key'; Meta = @{ Type = 'Registry'; ComparisonMethod = 'AllowedValues'; AllowedValues = @(4); ExpectedValue = 4; RequireExistingKey = $true }; Text = '`4` (solo si existe la clave)' }
  ) {
    . (Join-Path $Script:RepoRoot 'tools\PolicyTable.ps1')
    Get-PolicyTableExpected -Meta ([PSCustomObject]$Meta) | Should -BeExactly $Text
  }
}
