###############################################################################
# Docs.Tests.ps1
# Pester 5+ tests that keep the documentation in step with the code: the
# generated policy table is up to date, every configuration key is documented
# and the version of the tool has an entry in the changelog.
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
    . (Join-Path $Script:RepoRoot 'Modules\Templates.ps1')
    $readme = Read-Text (Join-Path $Script:RepoRoot 'README.md')
    $section = [regex]::Match($readme, '(?ms)^## Configuración\b.*?(?=^## )').Value
    $section | Should -Not -BeNullOrEmpty
    $missing = $ConfigTemplate.PSObject.Properties.Name | Where-Object { $section -notmatch ('`' + [regex]::Escape($_) + '`') }
    $missing | Should -BeNullOrEmpty
  }

  It 'has an entry in the changelog for the version of the tool' {
    . (Join-Path $Script:RepoRoot 'Modules\Version.ps1')
    $version = Get-WinEnsVersion
    $version | Should -Match '\A\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?\z'
    Read-Text (Join-Path $Script:RepoRoot 'CHANGELOG.md') | Should -Match ('(?m)^## \[' + [regex]::Escape($version) + '\]')
  }
}
