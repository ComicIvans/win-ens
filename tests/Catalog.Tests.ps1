###############################################################################
# Catalog.Tests.ps1
# Pester 5+ tests for the shared policy catalog: which file defines each policy
# of a profile, and which policies a profile executes. Uses a fake catalog and
# fake profiles in the Pester TestDrive.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeAll {
  . (Join-Path $PSScriptRoot '..\Modules\Catalog.ps1')

  $root = Join-Path $TestDrive 'tool'
  $catalog = Join-Path $root 'Policies'
  $profiles = Join-Path $root 'Profiles'
  foreach ($file in @('G1\A.ps1', 'G1\B.ps1', 'G2\C.ps1')) {
    New-Item -ItemType Directory -Path (Split-Path (Join-Path $catalog $file)) -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $catalog $file) -Value 'catalog'
  }

  function New-FakeProfile {
    param([string]$Name, [string]$Manifest, [string[]]$OwnFiles = @())
    $path = Join-Path $profiles $Name
    New-Item -ItemType Directory -Path $path -Force | Out-Null
    if ($Manifest) { Set-Content -LiteralPath (Join-Path $path 'profile.manifest.json') -Value $Manifest }
    foreach ($file in $OwnFiles) {
      New-Item -ItemType Directory -Path (Split-Path (Join-Path $path $file)) -Force | Out-Null
      Set-Content -LiteralPath (Join-Path $path $file) -Value 'own'
    }
    return $path
  }
}

Describe 'Resolve-PolicyScript' {
  It 'takes the policy from the catalog when the profile has no file of its own' {
    $path = New-FakeProfile -Name 'P1'
    $resolved = Resolve-PolicyScript -ProfileName 'P1' -GroupName 'G1' -PolicyName 'A' -ProfilePath $path -CatalogPath $catalog
    $resolved.Source | Should -Be 'Catalog'
    $resolved.Path | Should -Be (Join-Path $catalog 'G1\A.ps1')
  }

  It 'prefers the file of the profile, which replaces the one of the catalog' {
    $path = New-FakeProfile -Name 'P2' -OwnFiles @('G1\A.ps1')
    $resolved = Resolve-PolicyScript -ProfileName 'P2' -GroupName 'G1' -PolicyName 'A' -ProfilePath $path -CatalogPath $catalog
    $resolved.Source | Should -Be 'Profile'
    $resolved.Path | Should -Be (Join-Path $path 'G1\A.ps1')
  }

  It 'returns $null for <Case>' -ForEach @(
    @{ Case = 'a policy that does not exist'; Group = 'G1'; Policy = 'Z' }
    @{ Case = 'a policy of another group'; Group = 'G2'; Policy = 'A' }
    @{ Case = 'a name that leaves the folder'; Group = '..'; Policy = 'A' }
    @{ Case = 'a policy name with a path'; Group = 'G1'; Policy = '..\G2\C' }
  ) {
    $path = New-FakeProfile -Name 'P3'
    Resolve-PolicyScript -ProfileName 'P3' -GroupName $Group -PolicyName $Policy -ProfilePath $path -CatalogPath $catalog | Should -BeNullOrEmpty
  }
}

Describe 'Test-PolicyGroup' {
  It 'finds groups of the catalog and groups of the profile only' {
    $path = New-FakeProfile -Name 'P4' -OwnFiles @('G7\X.ps1')
    Test-PolicyGroup -ProfileName 'P4' -GroupName 'G2' -ProfilePath $path -CatalogPath $catalog | Should -BeTrue
    Test-PolicyGroup -ProfileName 'P4' -GroupName 'G7' -ProfilePath $path -CatalogPath $catalog | Should -BeTrue
    Test-PolicyGroup -ProfileName 'P4' -GroupName 'G8' -ProfilePath $path -CatalogPath $catalog | Should -BeFalse
    Test-PolicyGroup -ProfileName 'P4' -GroupName '..' -ProfilePath $path -CatalogPath $catalog | Should -BeFalse
  }
}

Describe 'Get-ProfilePolicyList' {
  It 'keeps the order of the manifest and appends the profile''s own policies that it does not list' {
    $path = New-FakeProfile -Name 'P5' -Manifest '{"Name":"P5","Groups":[{"Name":"G2","Policies":["C"]},{"Name":"G1","Policies":["B","A"]}]}' -OwnFiles @('G1\D.ps1', 'G0\E.ps1')
    $list = Get-ProfilePolicyList -ProfilePath $path -CatalogPath $catalog
    @($list.Groups | ForEach-Object { "$($_.Name): $($_.Policies -join ',')" }) | Should -Be @('G2: C', 'G1: B,A,D', 'G0: E')
    @($list.Scripts | ForEach-Object { "$($_.Group)/$($_.Policy)=$($_.Source)" }) | Should -Be @('G2/C=Catalog', 'G1/B=Catalog', 'G1/A=Catalog', 'G1/D=Profile', 'G0/E=Profile')
    $list.Missing | Should -BeNullOrEmpty
  }

  It 'reports the policies of the manifest that do not exist, without executing them' {
    $path = New-FakeProfile -Name 'P6' -Manifest '{"Name":"P6","Groups":[{"Name":"G1","Policies":["A","Gone"]},{"Name":"G9","Policies":["Gone"]}]}'
    $list = Get-ProfilePolicyList -ProfilePath $path -CatalogPath $catalog
    $list.Missing | Should -Be @('G1/Gone', 'G9/Gone')
    @($list.Groups | ForEach-Object { "$($_.Name): $($_.Policies -join ',')" }) | Should -Be @('G1: A')
    @($list.Listed | ForEach-Object { "$($_.Name): $($_.Policies -join ',')" }) | Should -Be @('G1: A,Gone', 'G9: Gone')
  }

  It 'does not add the policies of the catalog that the manifest does not list' {
    $path = New-FakeProfile -Name 'P7' -Manifest '{"Name":"P7","Groups":[{"Name":"G1","Policies":["A"]}]}'
    $list = Get-ProfilePolicyList -ProfilePath $path -CatalogPath $catalog
    @($list.Scripts).Count | Should -Be 1
  }

  It 'does not list twice a policy whose file name differs from the manifest only in case' {
    $path = New-FakeProfile -Name 'P9' -Manifest '{"Name":"P9","Groups":[{"Name":"G1","Policies":["A","A"]}]}' -OwnFiles @('g1\a.ps1')
    $list = Get-ProfilePolicyList -ProfilePath $path -CatalogPath $catalog
    @($list.Listed | ForEach-Object { "$($_.Name): $($_.Policies -join ',')" }) | Should -Be @('G1: A')
    @($list.Scripts).Count | Should -Be 1
    $list.Scripts[0].Source | Should -Be 'Profile'
  }

  It 'works without a manifest, with the profile''s own policies only' {
    $path = New-FakeProfile -Name 'P8' -OwnFiles @('G1\B.ps1', 'G1\A.ps1')
    $list = Get-ProfilePolicyList -ProfilePath $path -CatalogPath $catalog
    $list.Manifest | Should -BeNullOrEmpty
    $list.Groups[0].Policies | Should -Be @('A', 'B')
    @($list.Scripts | Where-Object { $_.Source -ne 'Profile' }).Count | Should -Be 0
  }
}
