###############################################################################
# Config.Tests.ps1
# Pester 5+ tests for config.json: it is only written when its content changes,
# as UTF-8 with BOM, and unknown keys are kept. The modules are copied to the
# Pester TestDrive with a fake profile and catalog, so the real config.json is
# never touched.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeAll {
  $Script:PreviousConfig = Get-Variable -Name Config -Scope Global -ValueOnly -ErrorAction SilentlyContinue
  $root = Join-Path $TestDrive 'tool'
  New-Item -ItemType Directory -Path (Join-Path $root 'Modules'), (Join-Path $root 'Policies\G1'), (Join-Path $root 'Profiles\Media_T') -Force | Out-Null
  foreach ($module in @('Config.ps1', 'Catalog.ps1', 'Utils.ps1', 'Templates.ps1')) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot "..\Modules\$module") -Destination (Join-Path $root "Modules\$module")
  }
  Set-Content -LiteralPath (Join-Path $root 'Policies\G1\A.ps1') -Value '#'
  Set-Content -LiteralPath (Join-Path $root 'Profiles\Media_T\profile.manifest.json') -Value '{"Name":"Media_T","Groups":[{"Name":"G1","Policies":["A"]}]}'

  . (Join-Path $root 'Modules\Utils.ps1')
  . (Join-Path $root 'Modules\Templates.ps1')
  . (Join-Path $root 'Modules\Config.ps1')
  $Script:Warnings = New-Object System.Collections.Generic.List[string]
  function Show-Info { param($Message, [switch]$NoConsole) }
  function Show-Success { param($Message, [switch]$NoConsole) }
  function Show-Warning { param($Message, [switch]$NoConsole) $Script:Warnings.Add($Message) }
  function Exit-WithError { param($Message, $Code) throw $Message }

  $configPath = Join-Path $root 'config.json'
}

AfterAll {
  $Global:Config = $Script:PreviousConfig
}

Describe 'Save-Config' {
  BeforeEach {
    Remove-Item -LiteralPath $configPath -ErrorAction SilentlyContinue
    $Global:Config = [ordered]@{ A = 1; Text = 'Título'; ScriptsEnabled = [ordered]@{} }
  }

  It 'creates the file as UTF-8 with BOM' {
    Save-Config -ConfigFile 'config.json'
    $bytes = [System.IO.File]::ReadAllBytes($configPath)
    ($bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) | Should -BeTrue
    (Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json).Text | Should -Be 'Título'
  }

  It 'does not rewrite a file with the same content in another format' {
    $custom = '{"A":1,"Text":"Título","ScriptsEnabled":{}}'
    [System.IO.File]::WriteAllText($configPath, $custom, [System.Text.UTF8Encoding]::new($false))
    Save-Config -ConfigFile 'config.json'
    [System.IO.File]::ReadAllText($configPath) | Should -Be $custom
  }

  It 'rewrites the file when a value changes, keeping its unknown keys' {
    [System.IO.File]::WriteAllText($configPath, '{"A":1,"Text":"Título","ScriptsEnabled":{},"Typo":"keep me"}', [System.Text.UTF8Encoding]::new($false))
    $Global:Config.A = 2
    Save-Config -ConfigFile 'config.json'
    $saved = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $saved.A | Should -Be 2
    $saved.Typo | Should -Be 'keep me'
  }
}

Describe 'Initialize-Configuration' {
  BeforeEach {
    Remove-Item -LiteralPath $configPath -ErrorAction SilentlyContinue
    $Script:Warnings.Clear()
  }

  It 'creates config.json with the policies of the manifest, taken from the catalog' {
    Initialize-Configuration -ConfigFile 'config.json'
    $saved = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $saved.ScriptsEnabled.Media_T.G1.A | Should -BeTrue
  }

  It 'does not modify config.json when it loads it again, even if another version of PowerShell formatted it' {
    Initialize-Configuration -ConfigFile 'config.json'
    # Same content in another format (compressed, without BOM): it must not be rewritten
    $compact = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json | ConvertTo-Json -Depth 10 -Compress
    [System.IO.File]::WriteAllText($configPath, $compact, [System.Text.UTF8Encoding]::new($false))
    Initialize-Configuration -ConfigFile 'config.json'
    [System.IO.File]::ReadAllText($configPath) | Should -BeExactly $compact
    $Global:Config.MaxValidationIterations | Should -BeOfType [int]
  }

  It 'warns about unknown keys and keeps them in the file' {
    Initialize-Configuration -ConfigFile 'config.json'
    $json = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $json | Add-Member -NotePropertyName LegalNoticeCaptio -NotePropertyValue 'Aviso' -Force
    [System.IO.File]::WriteAllText($configPath, ($json | ConvertTo-Json -Depth 10), [System.Text.UTF8Encoding]::new($true))
    Initialize-Configuration -ConfigFile 'config.json'
    @($Script:Warnings | Where-Object { $_ -match 'LegalNoticeCaptio' }).Count | Should -Be 1
    (Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json).LegalNoticeCaptio | Should -Be 'Aviso'
    $Global:Config.Contains('LegalNoticeCaptio') | Should -BeFalse
  }
}
