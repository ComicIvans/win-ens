###############################################################################
# Manifest.Tests.ps1
# Pester 5+ tests for the reading and writing of profile manifests. The folders of
# the profiles and of the catalog are mocked to a fake profile and a fake
# catalog in the Pester TestDrive.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery { . (Join-Path $PSScriptRoot 'TestHelpers.ps1'); Import-WinEnsForTest }

InModuleScope WinEns {
  BeforeAll {
    Reset-WinEnsState

    $root = Join-Path $TestDrive 'tool'
    $script:ManifestTestRoot = $root
    New-Item -ItemType Directory -Path (Join-Path $root 'Profiles') -Force | Out-Null
    # Profiles and shared catalog of the fake tool root
    Mock Get-ProfilesRootPath { Join-Path $script:ManifestTestRoot 'Profiles' }
    Mock Get-PolicyCatalogPath { Join-Path $script:ManifestTestRoot 'Policies' }
    Mock Show-Info { }
    Mock Exit-WithError { throw $Message }
    $script:Warnings = New-Object System.Collections.Generic.List[string]
    Mock Show-Warning { $script:Warnings.Add($Message) }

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

  AfterAll {
    Reset-WinEnsState
  }

  Describe 'Get-ProfileManifest' {
    It 'keeps the Baseline of the manifest, and executes the policies it does not list without writing it' {
      $script:Warnings.Clear()
      $json = '{ "Name": "Media_X", "Baseline": { "Guide": "CCN-STIC-599AB23", "Category": "MEDIA", "Information": "Estándar" }, "Groups": [ { "Name": "G1", "Policies": [ "B" ] } ] }'
      $path = New-FakeProfile -Name 'Media_X' -Manifest $json
      $manifest = Get-ProfileManifest -ProfileName 'Media_X'
      $manifest.Baseline.Guide | Should -Be 'CCN-STIC-599AB23'
      $manifest.Baseline.Information | Should -Be 'Estándar'
      $manifest.Groups[0].Policies | Should -Be @('B', 'A')
      # Phase B (finding 44): the manifest is only written by tools\Update-Manifests.ps1
      [System.IO.File]::ReadAllText($path).TrimStart([char]0xFEFF) | Should -Be $json
    }

    It 'warns once about the policies of the profile that the manifest does not list' {
      $script:Warnings.Clear()
      New-FakeProfile -Name 'Media_W' -Manifest '{ "Name": "Media_W", "Groups": [ { "Name": "G1", "Policies": [ "B" ] } ] }' | Out-Null
      Get-ProfileManifest -ProfileName 'Media_W' | Out-Null
      $unlisted = @($script:Warnings | Where-Object { $_ -match 'Update-Manifests' })
      $unlisted.Count | Should -Be 1
      $unlisted[0] | Should -Match 'G1/A'
      $unlisted[0] | Should -Not -Match 'G1/B'
    }

    It 'does not warn when the manifest lists every policy of the profile' {
      $script:Warnings.Clear()
      New-FakeProfile -Name 'Media_F' -Manifest '{ "Name": "Media_F", "Groups": [ { "Name": "G1", "Policies": [ "B", "A" ] } ] }' | Out-Null
      Get-ProfileManifest -ProfileName 'Media_F' | Out-Null
      $script:Warnings.Count | Should -Be 0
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
      $script:Warnings.Clear()
      $path = Join-Path $root 'Profiles\Media_M'
      New-Item -ItemType Directory -Path $path -Force | Out-Null
      $json = '{"Name":"Media_M","Groups":[{"Name":"G2","Policies":["C1","Gone"]},{"Name":"G9","Policies":["Gone"]}]}'
      [System.IO.File]::WriteAllText((Join-Path $path 'profile.manifest.json'), $json, [System.Text.UTF8Encoding]::new($true))
      $manifest = Get-ProfileManifest -ProfileName 'Media_M'
      @($manifest.Groups).Count | Should -Be 1
      $manifest.Groups[0].Policies | Should -Be @('C1')
      @($script:Warnings | Where-Object { $_ -match 'G2/Gone' }).Count | Should -Be 1
      @($script:Warnings | Where-Object { $_ -match 'G9/Gone' }).Count | Should -Be 1
      $manifest.Missing | Should -Be @('G2/Gone', 'G9/Gone')
      [System.IO.File]::ReadAllText((Join-Path $path 'profile.manifest.json')) | Should -Be $json
    }

    It 'does not add a Baseline, nor create the manifest, when the profile has none' {
      $path = New-FakeProfile -Name 'Media_Y'
      $manifest = Get-ProfileManifest -ProfileName 'Media_Y'
      $manifest.PSObject.Properties.Name | Should -Not -Contain 'Baseline'
      $manifest.Groups[0].Policies | Should -Be @('A', 'B')
      Test-Path -LiteralPath $path | Should -BeFalse
    }
  }

  Describe 'Sync-ProfileManifestFile (tools\Update-Manifests.ps1)' {
    It 'adds the policies of the profile, keeps the Baseline and writes the manifest with BOM and CRLF' {
      $path = New-FakeProfile -Name 'Media_S' -Manifest '{ "Name": "Media_S", "Baseline": { "Guide": "G", "Category": "MEDIA", "Information": "Estándar" }, "Groups": [ { "Name": "G1", "Policies": [ "B" ] } ] }'
      $result = Sync-ProfileManifestFile -ProfilePath (Split-Path -Path $path -Parent) -CatalogPath (Join-Path $root 'Policies')
      $result.Changed | Should -BeTrue
      @($result.Unlisted) | Should -Be @('G1/A')
      $bytes = [System.IO.File]::ReadAllBytes($path)
      ($bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) | Should -BeTrue
      $text = [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8)
      $text | Should -Match "`r`n"
      $text | Should -Not -Match "[^`r]`n"
      $saved = $text | ConvertFrom-Json
      $saved.Baseline.Information | Should -Be 'Estándar'
      @($saved.Groups[0].Policies) | Should -Be @('B', 'A')
    }

    It 'does not write the manifest again when its content does not change' {
      $path = New-FakeProfile -Name 'Media_Z' -Manifest '{ "Name": "Media_Z", "Groups": [ { "Name": "G1", "Policies": [ "B", "A" ] } ] }'
      $profilePath = Split-Path -Path $path -Parent
      (Sync-ProfileManifestFile -ProfilePath $profilePath -CatalogPath (Join-Path $root 'Policies')).Changed | Should -BeTrue
      $written = [System.IO.File]::ReadAllText($path)
      $second = Sync-ProfileManifestFile -ProfilePath $profilePath -CatalogPath (Join-Path $root 'Policies')
      $second.Changed | Should -BeFalse
      @($second.Unlisted).Count | Should -Be 0
      [System.IO.File]::ReadAllText($path) | Should -Be $written
    }

    It 'keeps the policies of the manifest that do not exist' {
      $path = Join-Path $root 'Profiles\Media_K'
      New-Item -ItemType Directory -Path $path -Force | Out-Null
      [System.IO.File]::WriteAllText((Join-Path $path 'profile.manifest.json'), '{"Name":"Media_K","Groups":[{"Name":"G2","Policies":["C1","Gone"]}]}', [System.Text.UTF8Encoding]::new($true))
      Sync-ProfileManifestFile -ProfilePath $path -CatalogPath (Join-Path $root 'Policies') | Out-Null
      $saved = Get-Content -LiteralPath (Join-Path $path 'profile.manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
      @($saved.Groups[0].Policies) | Should -Be @('C1', 'Gone')
    }
  }

  Describe 'Get-ProfileBaseline' {
    It 'returns the guide, category and information of the profile' {
      New-FakeProfile -Name 'Media_B' -Manifest '{ "Name": "Media_B", "Baseline": { "Guide": "CCN-STIC-599AB25", "Category": "MEDIA", "Information": "Estándar" }, "Groups": [] }' | Out-Null
      $baseline = Get-ProfileBaseline -ProfileName 'Media_B'
      $baseline.Guide | Should -Be 'CCN-STIC-599AB25'
      $baseline.Category | Should -Be 'MEDIA'
      $baseline.Information | Should -Be 'Estándar'
      $baseline.Edition | Should -Be ''
    }

    It 'returns the edition of the guide when the manifest has it' {
      New-FakeProfile -Name 'Media_E' -Manifest '{ "Name": "Media_E", "Baseline": { "Guide": "CCN-STIC-599AB25", "Category": "MEDIA", "Information": "ENS", "Edition": "Cliente independiente" }, "Groups": [] }' | Out-Null
      (Get-ProfileBaseline -ProfileName 'Media_E').Edition | Should -Be 'Cliente independiente'
    }

    It 'returns $null, without throwing, when <Case>' -ForEach @(
      @{ Case = 'the manifest has no Baseline'; Name = 'Media_NB'; Manifest = '{ "Name": "Media_NB", "Groups": [] }' }
      @{ Case = 'the manifest is not valid JSON'; Name = 'Media_BAD'; Manifest = '{ "Name": ' }
      @{ Case = 'the profile has no manifest'; Name = 'Media_NM'; Manifest = '' }
    ) {
      New-FakeProfile -Name $Name -Manifest $Manifest | Out-Null
      Get-ProfileBaseline -ProfileName $Name | Should -BeNullOrEmpty
    }

    It 'returns $null for a name that is not a profile folder name, or a profile that does not exist' {
      Get-ProfileBaseline -ProfileName '..\Otro' | Should -BeNullOrEmpty
      Get-ProfileBaseline -ProfileName 'NoExiste' | Should -BeNullOrEmpty
    }
  }

  Describe 'Legacy profiles and notices' {
    It 'keeps Legacy and Notice when it reads the manifest for an execution' {
      New-FakeProfile -Name 'Media_L' -Manifest '{ "Name": "Media_L", "Baseline": { "Guide": "CCN-STIC-599AB23", "Category": "MEDIA", "Information": "Estándar" }, "Legacy": true, "Notice": "Guía sustituida por la 599AB25.", "Groups": [ { "Name": "G1", "Policies": [ "B", "A" ] } ] }' | Out-Null
      $manifest = Get-ProfileManifest -ProfileName 'Media_L'
      $manifest.Legacy | Should -BeTrue
      $manifest.Notice | Should -Be 'Guía sustituida por la 599AB25.'
    }

    It 'leaves them out for a profile of the current guide' {
      New-FakeProfile -Name 'Media_N' -Manifest '{ "Name": "Media_N", "Groups": [ { "Name": "G1", "Policies": [ "B", "A" ] } ] }' | Out-Null
      $manifest = Get-ProfileManifest -ProfileName 'Media_N'
      (Test-HasProperty $manifest 'Legacy') | Should -BeFalse
      (Test-HasProperty $manifest 'Notice') | Should -BeFalse
      Test-ProfileLegacy -ProfileName 'Media_N' | Should -BeFalse
    }

    It 'reads the header of a manifest without the groups, and tells a legacy profile' {
      New-FakeProfile -Name 'Media_H' -Manifest '{ "Name": "Media_H", "Baseline": { "Guide": "CCN-STIC-599AB23", "Category": "MEDIA", "Information": "Estándar" }, "Legacy": true, "Notice": " Aviso ", "Groups": [] }' | Out-Null
      $header = Get-ProfileManifestHeader -ProfileName 'Media_H'
      $header.Legacy | Should -BeTrue
      $header.Notice | Should -Be 'Aviso'
      $header.Baseline.Guide | Should -Be 'CCN-STIC-599AB23'
      Test-ProfileLegacy -ProfileName 'Media_H' | Should -BeTrue
      Get-ProfileManifestHeader -ProfileName '..\Otro' | Should -BeNullOrEmpty
      Test-ProfileLegacy -ProfileName 'NoExiste' | Should -BeFalse
    }

    It 'keeps Legacy and Notice, in their place, when tools\Update-Manifests.ps1 writes the manifest' {
      $path = New-FakeProfile -Name 'Media_W' -Manifest '{ "Name": "Media_W", "Baseline": { "Guide": "CCN-STIC-599AB23" }, "Legacy": true, "Notice": "Aviso del perfil", "Groups": [ { "Name": "G1", "Policies": [ "B" ] } ] }'
      Sync-ProfileManifestFile -ProfilePath (Split-Path -Path $path -Parent) -CatalogPath (Join-Path $root 'Policies') | Out-Null
      $text = [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8)
      $text | Should -Match '(?s)"Baseline".*"Legacy": true,\r\n  "Notice": "Aviso del perfil",\r\n  "Groups"'
      $saved = $text | ConvertFrom-Json
      @($saved.Groups[0].Policies) | Should -Be @('B', 'A')
    }
  }
}
