###############################################################################
# Manifest.Tests.ps1
# Pester 5+ tests for the synchronization of profile manifests. The module is
# copied to the Pester TestDrive with a fake profile.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeAll {
  $root = Join-Path $TestDrive 'tool'
  New-Item -ItemType Directory -Path (Join-Path $root 'Modules') -Force | Out-Null
  Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\Modules\Manifest.ps1') -Destination (Join-Path $root 'Modules\Manifest.ps1')
  . (Join-Path $root 'Modules\Manifest.ps1')
  function Show-Info { param($Message, [switch]$NoConsole) }
  function Exit-WithError { param($Message) throw $Message }

  function New-FakeProfile {
    param([string]$Name, [string]$Manifest)
    $path = Join-Path $root "Profiles\$Name"
    New-Item -ItemType Directory -Path (Join-Path $path 'G1') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $path 'G1\B.ps1') -Value '#'
    Set-Content -LiteralPath (Join-Path $path 'G1\A.ps1') -Value '#'
    if ($Manifest) { [System.IO.File]::WriteAllText((Join-Path $path 'profile.manifest.json'), $Manifest, [System.Text.UTF8Encoding]::new($true)) }
    return (Join-Path $path 'profile.manifest.json')
  }
}

Describe 'Get-ProfileManifest' {
  It 'keeps the Baseline of the manifest when it synchronizes it' {
    $path = New-FakeProfile -Name 'Media_X' -Manifest '{ "Name": "Media_X", "Baseline": { "Guide": "CCN-STIC-599AB23", "Category": "MEDIA", "Information": "Estándar" }, "Groups": [ { "Name": "G1", "Policies": [ "B" ] } ] }'
    $manifest = Get-ProfileManifest -ProfileName 'Media_X'
    $manifest.Baseline.Guide | Should -Be 'CCN-STIC-599AB23'
    $manifest.Baseline.Information | Should -Be 'Estándar'
    $manifest.Groups[0].Policies | Should -Be @('B', 'A')
    $saved = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
    $saved.Baseline.Category | Should -Be 'MEDIA'
    $saved.Baseline.Information | Should -Be 'Estándar'
  }

  It 'writes the manifest with BOM, and only when its content changes' {
    $path = New-FakeProfile -Name 'Media_Z' -Manifest '{ "Name": "Media_Z", "Baseline": { "Guide": "G", "Category": "MEDIA", "Information": "Estándar" }, "Groups": [ { "Name": "G1", "Policies": [ "B" ] } ] }'
    Get-ProfileManifest -ProfileName 'Media_Z' | Out-Null
    $bytes = [System.IO.File]::ReadAllBytes($path)
    ($bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) | Should -BeTrue
    # Same content in another format: it is not rewritten
    $custom = '{"Name":"Media_Z","Baseline":{"Guide":"G","Category":"MEDIA","Information":"Estándar"},"Groups":[{"Name":"G1","Policies":["B","A"]}]}'
    [System.IO.File]::WriteAllText($path, $custom, [System.Text.UTF8Encoding]::new($true))
    Get-ProfileManifest -ProfileName 'Media_Z' | Out-Null
    [System.IO.File]::ReadAllText($path) | Should -Be $custom
  }

  It 'does not add a Baseline when the manifest has none' {
    $path = New-FakeProfile -Name 'Media_Y'
    $manifest = Get-ProfileManifest -ProfileName 'Media_Y'
    $manifest.PSObject.Properties.Name | Should -Not -Contain 'Baseline'
    $manifest.Groups[0].Policies | Should -Be @('A', 'B')
    (Get-Content -LiteralPath $path -Raw -Encoding UTF8) | Should -Not -Match 'Baseline'
  }
}
