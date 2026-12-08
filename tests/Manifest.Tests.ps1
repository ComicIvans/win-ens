###############################################################################
# Manifest.Tests.ps1
# Pester 5+ tests for the synchronization of profile manifests. The modules are
# copied to the Pester TestDrive with a fake profile and a fake catalog.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeAll {
  $root = Join-Path $TestDrive 'tool'
  New-Item -ItemType Directory -Path (Join-Path $root 'Modules') -Force | Out-Null
  foreach ($module in @('Manifest.ps1', 'Catalog.ps1')) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot "..\Modules\$module") -Destination (Join-Path $root "Modules\$module")
  }
  . (Join-Path $root 'Modules\Manifest.ps1')
  function Show-Info { param($Message, [switch]$NoConsole) }
  function Exit-WithError { param($Message) throw $Message }
  $Script:Warnings = New-Object System.Collections.Generic.List[string]
  function Show-Warning { param($Message, [switch]$NoConsole) $Script:Warnings.Add($Message) }

  # Shared catalog with two policies
  New-Item -ItemType Directory -Path (Join-Path $root 'Policies\G2') -Force | Out-Null
  Set-Content -LiteralPath (Join-Path $root 'Policies\G2\C1.ps1') -Value '#'
  Set-Content -LiteralPath (Join-Path $root 'Policies\G2\C2.ps1') -Value '#'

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

  It 'takes the policies the manifest lists from the catalog, without adding the rest of the catalog' {
    $path = Join-Path $root 'Profiles\Media_C'
    New-Item -ItemType Directory -Path $path -Force | Out-Null
    $json = '{"Name":"Media_C","Groups":[{"Name":"G2","Policies":["C2"]}]}'
    [System.IO.File]::WriteAllText((Join-Path $path 'profile.manifest.json'), $json, [System.Text.UTF8Encoding]::new($true))
    $manifest = Get-ProfileManifest -ProfileName 'Media_C'
    @($manifest.Groups).Count | Should -Be 1
    $manifest.Groups[0].Policies | Should -Be @('C2')
    [System.IO.File]::ReadAllText((Join-Path $path 'profile.manifest.json')) | Should -Be $json
  }

  It 'does not execute, but keeps in the manifest, a policy that exists neither in the profile nor in the catalog' {
    $Script:Warnings.Clear()
    $path = Join-Path $root 'Profiles\Media_M'
    New-Item -ItemType Directory -Path $path -Force | Out-Null
    $json = '{"Name":"Media_M","Groups":[{"Name":"G2","Policies":["C1","Gone"]},{"Name":"G9","Policies":["Gone"]}]}'
    [System.IO.File]::WriteAllText((Join-Path $path 'profile.manifest.json'), $json, [System.Text.UTF8Encoding]::new($true))
    $manifest = Get-ProfileManifest -ProfileName 'Media_M'
    @($manifest.Groups).Count | Should -Be 1
    $manifest.Groups[0].Policies | Should -Be @('C1')
    @($Script:Warnings | Where-Object { $_ -match 'G2/Gone' }).Count | Should -Be 1
    @($Script:Warnings | Where-Object { $_ -match 'G9/Gone' }).Count | Should -Be 1
    $manifest.Missing | Should -Be @('G2/Gone', 'G9/Gone')
    [System.IO.File]::ReadAllText((Join-Path $path 'profile.manifest.json')) | Should -Be $json
  }

  It 'does not add a Baseline when the manifest has none' {
    $path = New-FakeProfile -Name 'Media_Y'
    $manifest = Get-ProfileManifest -ProfileName 'Media_Y'
    $manifest.PSObject.Properties.Name | Should -Not -Contain 'Baseline'
    $manifest.Groups[0].Policies | Should -Be @('A', 'B')
    (Get-Content -LiteralPath $path -Raw -Encoding UTF8) | Should -Not -Match 'Baseline'
  }
}
