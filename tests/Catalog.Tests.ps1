###############################################################################
# Catalog.Tests.ps1
# Pester 5+ tests for the shared policy catalog: which file defines each policy
# of a profile, which policies a profile executes, the schema of a policy, the
# exceptions of the organisation and the text of the manifests. Uses a fake catalog and
# fake profiles in the Pester TestDrive.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery { . (Join-Path $PSScriptRoot 'TestHelpers.ps1'); Import-WinEnsForTest }

InModuleScope WinEns {
  BeforeAll {
    Reset-WinEnsState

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

  AfterAll {
    Reset-WinEnsState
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

  Describe 'Test-PolicyDefinitionSchema' {
    It 'accepts a valid policy of type <Type>' -ForEach @(
      @{ Type = 'Registry'; Meta = @{ Name = 'R'; Type = 'Registry'; ValueKind = 'DWord'; ComparisonMethod = 'AllowedValues'; AllowedValues = @(1) } }
      @{ Type = 'Security'; Meta = @{ Name = 'S'; Type = 'Security'; Area = 'Privilege Rights'; ComparisonMethod = 'PrivilegeSet'; ToleratedValues = @('*S-1-5-32-544') } }
      @{ Type = 'Service'; Meta = @{ Name = 'V'; Type = 'Service'; AccessRisk = 'MobileBroadband' } }
      @{ Type = 'Custom'; Meta = @{ Name = 'C'; Type = 'Custom'; AccessRisk = $null; AppliesTo = 'DomainMember'; Source = 'Guía'; Reference = 'CCN-STIC-599AB25'; MinBuild = 19041; MaxBuild = 26100; RequiresRestart = $true } }
    ) {
      $problems = Test-PolicyDefinitionSchema -PolicyMeta ([PSCustomObject]$Meta)
      @($problems).Count | Should -Be 0
    }

    It 'rejects <Case>' -ForEach @(
      @{ Case = 'an unknown type'; Meta = @{ Type = 'Firewall' }; Pattern = 'Tipo de política' }
      @{ Case = 'a comparison method of another type'; Meta = @{ Type = 'Registry'; ValueKind = 'DWord'; ComparisonMethod = 'PrivilegeSet' }; Pattern = 'Método de comparación' }
      @{ Case = 'a registry policy without comparison method'; Meta = @{ Type = 'Registry'; ValueKind = 'DWord' }; Pattern = 'Método de comparación' }
      @{ Case = 'a service policy with a numeric method'; Meta = @{ Type = 'Service'; ComparisonMethod = 'LessOrEqual' }; Pattern = 'Service' }
      @{ Case = 'AllowedValues without values'; Meta = @{ Type = 'Registry'; ValueKind = 'DWord'; ComparisonMethod = 'AllowedValues'; AllowedValues = @() }; Pattern = 'AllowedValues' }
      @{ Case = 'an unknown registry value type'; Meta = @{ Type = 'Registry'; ValueKind = 'Binary'; ComparisonMethod = 'NotEmpty' }; Pattern = 'Tipo de valor de registro' }
      @{ Case = 'an unknown security area'; Meta = @{ Type = 'Security'; Area = 'Firewall'; ComparisonMethod = 'LessOrEqual' }; Pattern = 'Área de seguridad' }
      @{ Case = 'an unknown AccessRisk'; Meta = @{ Type = 'Service'; AccessRisk = 'Bluetooth' }; Pattern = 'AccessRisk' }
      @{ Case = 'an unknown AppliesTo'; Meta = @{ Type = 'Service'; AppliesTo = 'Workgroup' }; Pattern = 'AppliesTo' }
      @{ Case = 'an unknown Source'; Meta = @{ Type = 'Service'; Source = 'Internet' }; Pattern = 'Source' }
      @{ Case = 'an empty Reference'; Meta = @{ Type = 'Service'; Reference = ' ' }; Pattern = 'Reference' }
      @{ Case = 'a RequiresRestart that is not a boolean'; Meta = @{ Type = 'Service'; RequiresRestart = 'yes' }; Pattern = 'RequiresRestart' }
      @{ Case = 'ToleratedValues with a method other than PrivilegeSet'; Meta = @{ Type = 'Security'; Area = 'System Access'; ComparisonMethod = 'LessOrEqual'; ToleratedValues = @('x') }; Pattern = 'ToleratedValues' }
      @{ Case = 'a MinBuild that is not a positive integer'; Meta = @{ Type = 'Service'; MinBuild = 'win11' }; Pattern = 'MinBuild' }
      @{ Case = 'a MinBuild greater than MaxBuild'; Meta = @{ Type = 'Service'; MinBuild = 22000; MaxBuild = 19045 }; Pattern = 'MaxBuild' }
    ) {
      $problemList = Test-PolicyDefinitionSchema -PolicyMeta ([PSCustomObject]$Meta)
      $problems = @($problemList)
      $problems.Count | Should -BeGreaterThan 0
      ($problems -join ' ') | Should -Match $Pattern
    }
  }

  Describe 'Get-PolicyRequiresRestart' {
    It 'is <Expected> for <Case>' -ForEach @(
      @{ Case = 'a service'; Meta = @{ Type = 'Service' }; Expected = $true }
      @{ Case = 'a user right'; Meta = @{ Type = 'Security'; Area = 'Privilege Rights' }; Expected = $true }
      @{ Case = 'a password setting'; Meta = @{ Type = 'Security'; Area = 'System Access' }; Expected = $false }
      @{ Case = 'a setting of the users'; Meta = @{ Type = 'Registry'; Path = 'HKCU:\Software\Policies\X' }; Expected = $true }
      @{ Case = 'User Account Control'; Meta = @{ Type = 'Registry'; Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Property = 'EnableLUA' }; Expected = $true }
      @{ Case = 'another setting of the computer'; Meta = @{ Type = 'Registry'; Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Property = 'ConsentPromptBehaviorAdmin' }; Expected = $false }
      @{ Case = 'an explicit value of the definition'; Meta = @{ Type = 'Service'; RequiresRestart = $false }; Expected = $false }
    ) {
      Get-PolicyRequiresRestart -PolicyMeta ([PSCustomObject]$Meta) | Should -Be $Expected
    }
  }

  Describe 'Get-PolicyNotApplicableReason' {
    BeforeAll {
      function New-FakeSystem {
        param([int]$Build = 26100, [int]$ProductType = 1, [string]$Domain = '', [switch]$NoManagement)
        [PSCustomObject]@{
          Version    = [PSCustomObject]@{ Build = $Build; ProductType = $ProductType }
          Management = $(if ($NoManagement) { $null } else { [PSCustomObject]@{ Domain = $Domain; EntraJoined = $false; Mdm = $false } })
        }
      }
    }

    It 'reports a policy of domain members on a standalone computer' {
      Get-PolicyNotApplicableReason -PolicyMeta ([PSCustomObject]@{ AppliesTo = 'DomainMember' }) -System (New-FakeSystem) | Should -Be 'Sin efecto en equipo independiente'
    }

    It 'applies a policy of domain members on a computer joined to a domain' {
      Get-PolicyNotApplicableReason -PolicyMeta ([PSCustomObject]@{ AppliesTo = 'DomainMember' }) -System (New-FakeSystem -Domain 'CONTOSO') | Should -BeNullOrEmpty
    }

    It 'reports a policy of domain controllers on a member workstation' {
      Get-PolicyNotApplicableReason -PolicyMeta ([PSCustomObject]@{ AppliesTo = 'DomainController' }) -System (New-FakeSystem -Domain 'CONTOSO') | Should -Match 'controlador de dominio'
      Get-PolicyNotApplicableReason -PolicyMeta ([PSCustomObject]@{ AppliesTo = 'DomainController' }) -System (New-FakeSystem -Domain 'CONTOSO' -ProductType 2) | Should -BeNullOrEmpty
    }

    It 'reports a policy outside its range of Windows builds' {
      Get-PolicyNotApplicableReason -PolicyMeta ([PSCustomObject]@{ MinBuild = 26200 }) -System (New-FakeSystem -Build 26100) | Should -Be 'No aplica en esta versión de Windows'
      Get-PolicyNotApplicableReason -PolicyMeta ([PSCustomObject]@{ MaxBuild = 19045 }) -System (New-FakeSystem -Build 26100) | Should -Be 'No aplica en esta versión de Windows'
      Get-PolicyNotApplicableReason -PolicyMeta ([PSCustomObject]@{ MinBuild = 19041; MaxBuild = 26100 }) -System (New-FakeSystem -Build 26100) | Should -BeNullOrEmpty
    }

    It 'reports nothing when the system information is not known' {
      Get-PolicyNotApplicableReason -PolicyMeta ([PSCustomObject]@{ AppliesTo = 'DomainMember'; MinBuild = 99999 }) -System $null | Should -BeNullOrEmpty
      Get-PolicyNotApplicableReason -PolicyMeta ([PSCustomObject]@{ AppliesTo = 'DomainMember' }) -System (New-FakeSystem -NoManagement) | Should -BeNullOrEmpty
    }
  }

  Describe 'Resolve-PolicyException' {
    BeforeAll {
      function New-ExceptionConfig {
        param([hashtable]$Entry, [object]$VirtualMachineExceptions = $null)
        $config = [PSCustomObject]@{ PolicyExceptions = @{ P = @{ X = $Entry } } }
        if ($null -ne $VirtualMachineExceptions) { $config | Add-Member -NotePropertyName VirtualMachineExceptions -NotePropertyValue $VirtualMachineExceptions }
        return $config
      }
    }

    It 'applies the alternative value of the exception to a numeric policy' {
      $meta = [PSCustomObject]@{ Name = 'X'; Type = 'Security'; Area = 'System Access'; ExpectedValue = 60; ComparisonMethod = 'LessOrEqual'; MinimumValue = 1 }
      Resolve-PolicyException -ProfileName 'P' -PolicyMeta $meta -Config (New-ExceptionConfig @{ Justification = 'Sistema heredado'; ApprovedBy = 'Comité'; Date = '2026-03-01'; Value = 90 })
      $meta.ExpectedValue | Should -Be 90
      $meta.Exception.HasValue | Should -BeTrue
      $meta.Exception.Value | Should -Be 90
      $meta.Exception.Justification | Should -Be 'Sistema heredado'
      $meta.Exception.ApprovedBy | Should -Be 'Comité'
      $meta.Exception.Date | Should -Be '2026-03-01'
    }

    It 'replaces the list of allowed values with the alternative value' {
      $meta = [PSCustomObject]@{ Name = 'X'; Type = 'Registry'; ValueKind = 'DWord'; ExpectedValue = 1; ComparisonMethod = 'AllowedValues'; AllowedValues = @(1, 2) }
      Resolve-PolicyException -ProfileName 'P' -PolicyMeta $meta -Config (New-ExceptionConfig @{ Justification = 'j'; Value = 0 })
      @($meta.AllowedValues) | Should -Be @(0)
      $meta.ExpectedValue | Should -Be 0
    }

    It 'keeps the expected set of a user right as a list when the exception gives one identity' {
      $meta = [PSCustomObject]@{ Name = 'X'; Type = 'Security'; Area = 'Privilege Rights'; ExpectedValue = @('*S-1-5-32-544'); ComparisonMethod = 'PrivilegeSet' }
      Resolve-PolicyException -ProfileName 'P' -PolicyMeta $meta -Config (New-ExceptionConfig @{ Justification = 'j'; Value = '*S-1-5-32-551' })
      ($meta.ExpectedValue -is [System.Array]) | Should -BeTrue
      @($meta.ExpectedValue) | Should -Be @('*S-1-5-32-551')
    }

    It 'declares a justified exception without changing the expected value when it has no Value' {
      $meta = [PSCustomObject]@{ Name = 'X'; Type = 'Service'; ExpectedValue = 'Disabled' }
      Resolve-PolicyException -ProfileName 'P' -PolicyMeta $meta -Config (New-ExceptionConfig @{ Justification = 'Lo usa la aplicación de nóminas' })
      $meta.ExpectedValue | Should -Be 'Disabled'
      $meta.Exception.HasValue | Should -BeFalse
      $meta.Exception.Value | Should -BeNullOrEmpty
      $meta.Exception.Justification | Should -Be 'Lo usa la aplicación de nóminas'
    }

    It 'leaves Exception empty for a policy without an exception' {
      $meta = [PSCustomObject]@{ Name = 'Y'; Type = 'Service'; ExpectedValue = 'Disabled' }
      Resolve-PolicyException -ProfileName 'P' -PolicyMeta $meta -Config (New-ExceptionConfig @{ Justification = 'j' })
      (Test-HasProperty $meta 'Exception') | Should -BeTrue
      $meta.Exception | Should -BeNullOrEmpty
    }

    It 'throws when <Case>' -ForEach @(
      @{ Case = 'the exception has no justification'; Meta = @{ Name = 'X'; Type = 'Service'; ExpectedValue = 'Disabled' }; Entry = @{ Justification = ' ' }; Pattern = 'justificación' }
      @{ Case = 'the value is below the minimum of the policy'; Meta = @{ Name = 'X'; Type = 'Security'; Area = 'System Access'; ExpectedValue = 60; ComparisonMethod = 'LessOrEqual'; MinimumValue = 1 }; Entry = @{ Justification = 'j'; Value = 0 }; Pattern = 'mínimo' }
      @{ Case = 'the value is not a number for a numeric policy'; Meta = @{ Name = 'X'; Type = 'Security'; Area = 'System Access'; ExpectedValue = 60; ComparisonMethod = 'LessOrEqual' }; Entry = @{ Justification = 'j'; Value = 'mucho' }; Pattern = 'entero' }
      @{ Case = 'a Custom policy gets a value'; Meta = @{ Name = 'X'; Type = 'Custom' }; Entry = @{ Justification = 'j'; Value = 1 }; Pattern = 'Custom' }
      @{ Case = 'a single-value policy gets a list'; Meta = @{ Name = 'X'; Type = 'Registry'; ValueKind = 'DWord'; ComparisonMethod = 'AllowedValues'; AllowedValues = @(1) }; Entry = @{ Justification = 'j'; Value = @(1, 2) }; Pattern = 'lista' }
      @{ Case = 'the value does not fit the registry value type'; Meta = @{ Name = 'X'; Type = 'Registry'; ValueKind = 'DWord'; ComparisonMethod = 'AllowedValues'; AllowedValues = @(1) }; Entry = @{ Justification = 'j'; Value = 'uno' }; Pattern = 'DWord' }
    ) {
      { Resolve-PolicyException -ProfileName 'P' -PolicyMeta ([PSCustomObject]$Meta) -Config (New-ExceptionConfig $Entry) } | Should -Throw -ExpectedMessage "*$Pattern*"
    }

    It 'declares the integration services of a virtual machine as justified exceptions' {
      $meta = [PSCustomObject]@{ Name = 'Service_vmicheartbeat'; Type = 'Service'; ExpectedValue = 'Disabled'; AccessRisk = 'VirtualMachine' }
      Resolve-PolicyException -ProfileName 'P' -PolicyMeta $meta -Config ([PSCustomObject]@{}) -VirtualizationPlatform 'Hyper-V'
      $meta.Exception.HasValue | Should -BeFalse
      $meta.Exception.Justification | Should -Match 'Máquina virtual'
    }

    It 'does not declare them on a physical computer, nor when VirtualMachineExceptions is false' {
      $meta = [PSCustomObject]@{ Name = 'Service_vmicheartbeat'; Type = 'Service'; ExpectedValue = 'Disabled'; AccessRisk = 'VirtualMachine' }
      Resolve-PolicyException -ProfileName 'P' -PolicyMeta $meta -Config ([PSCustomObject]@{}) -VirtualizationPlatform $null
      $meta.Exception | Should -BeNullOrEmpty
      Resolve-PolicyException -ProfileName 'P' -PolicyMeta $meta -Config ([PSCustomObject]@{ VirtualMachineExceptions = $false }) -VirtualizationPlatform 'Hyper-V'
      $meta.Exception | Should -BeNullOrEmpty
    }

    It 'prefers the exception of the organisation to the automatic one of a virtual machine' {
      $meta = [PSCustomObject]@{ Name = 'X'; Type = 'Service'; ExpectedValue = 'Disabled'; AccessRisk = 'VirtualMachine' }
      Resolve-PolicyException -ProfileName 'P' -PolicyMeta $meta -Config (New-ExceptionConfig @{ Justification = 'Propia' }) -VirtualizationPlatform 'Hyper-V'
      $meta.Exception.Justification | Should -Be 'Propia'
    }
  }

  Describe 'ConvertTo-ProfileManifestJson' {
    It 'writes the name, the Baseline and the groups with two spaces, CRLF and a final line break' {
      $text = ConvertTo-ProfileManifestJson -Name 'P' -Baseline ([PSCustomObject]@{ Guide = 'CCN-STIC-599AB25'; Category = 'MEDIA'; Information = 'Estándar' }) -Groups @([PSCustomObject]@{ Name = 'G1'; Policies = @('B', 'A') })
      $text | Should -BeLike "{`r`n  `"Name`": `"P`",*"
      $text.EndsWith("}`r`n") | Should -BeTrue
      $text | Should -Not -Match "[^`r]`n"
      $text | Should -Match 'Estándar'
      $parsed = $text | ConvertFrom-Json
      $parsed.Baseline.Category | Should -Be 'MEDIA'
      @($parsed.Groups[0].Policies) | Should -Be @('B', 'A')
    }

    It 'writes a group with one policy as a list, and leaves out a missing Baseline' {
      $text = ConvertTo-ProfileManifestJson -Name 'P' -Groups @([PSCustomObject]@{ Name = 'G1'; Policies = @('A') })
      $text | Should -Not -Match 'Baseline'
      $text | Should -Match '"Policies": \['
    }

    It 'writes an object with a single member as that member (<Case>)' -ForEach @(
      @{ Case = 'dictionary'; Value = [ordered]@{ Edition = 'mayo 2024' } }
      @{ Case = 'object'; Value = [PSCustomObject]@{ Edition = 'mayo 2024' } }
    ) {
      ConvertTo-CatalogJson -Value $Value | Should -BeExactly "{`r`n  `"Edition`": `"mayo 2024`"`r`n}"
    }
  }

  Describe 'Policy types added in 3.0.0' {
    BeforeAll {
      $script:SchemaSddl = 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)'
    }

    It 'accepts a valid policy of type <NewType>' -ForEach @(
      @{ NewType = 'FileSecurity'; Meta = @{ Name = 'F'; Description = 'Permisos de un archivo'; Type = 'FileSecurity'; Path = '%SystemRoot%\System32\at.exe'; Mode = 2; ExpectedValue = 'D:PAR(A;;FA;;;SY)(A;;FA;;;BA)'; ComparisonMethod = 'SecurityDescriptor'; AccessRisk = 'SystemFileAcl' } }
      @{ NewType = 'WindowsComponent (AppxPackage)'; Meta = @{ Name = 'W'; Description = 'Aplicación'; Type = 'WindowsComponent'; Kind = 'AppxPackage'; Pattern = 'Microsoft.BingNews*'; ExpectedValue = 'Absent'; ComparisonMethod = 'Absent'; AccessRisk = 'IrreversibleRemoval' } }
      @{ NewType = 'WindowsComponent (OptionalFeature)'; Meta = @{ Name = 'O'; Description = 'Características'; Type = 'WindowsComponent'; Kind = 'OptionalFeature'; ExpectedValue = @('NetFx4-AdvSrvs', 'Printing-PrintToPDFServices-Features'); ComparisonMethod = 'KeepOnly'; AccessRisk = 'IrreversibleRemoval'; RequiresRestart = $true } }
      @{ NewType = 'AuditSubcategory'; Meta = @{ Name = 'A'; Description = 'Inicio de sesión'; Type = 'AuditSubcategory'; SubcategoryGuid = '{0CCE9215-69AE-11D9-BED3-505054503030}'; ExpectedValue = 'SuccessAndFailure'; ComparisonMethod = 'AuditSetting' } }
    ) {
      $problemList = Test-PolicyDefinitionSchema -PolicyMeta ([PSCustomObject]$Meta)
      @($problemList) | Should -BeNullOrEmpty
    }

    It 'rejects <Case>' -ForEach @(
      @{ Case = 'a file ACL without the SystemFileAcl risk'; Meta = @{ Name = 'F'; Description = 'd'; Type = 'FileSecurity'; Path = 'C:\x'; Mode = 0; ExpectedValue = 'D:(A;;FA;;;SY)'; ComparisonMethod = 'SecurityDescriptor' }; Pattern = 'SystemFileAcl' }
      @{ Case = 'a file ACL that is not a DACL'; Meta = @{ Name = 'F'; Description = 'd'; Type = 'FileSecurity'; Path = 'C:\x'; Mode = 0; ExpectedValue = 'O:SYG:SY'; ComparisonMethod = 'SecurityDescriptor'; AccessRisk = 'SystemFileAcl' }; Pattern = 'SDDL' }
      @{ Case = 'a file ACL that Windows cannot read'; Meta = @{ Name = 'F'; Description = 'd'; Type = 'FileSecurity'; Path = 'C:\x'; Mode = 0; ExpectedValue = 'D:(nada)'; ComparisonMethod = 'SecurityDescriptor'; AccessRisk = 'SystemFileAcl' }; Pattern = 'SDDL' }
      @{ Case = 'a file mode out of range'; Meta = @{ Name = 'F'; Description = 'd'; Type = 'FileSecurity'; Path = 'C:\x'; Mode = 5; ExpectedValue = 'D:(A;;FA;;;SY)'; ComparisonMethod = 'SecurityDescriptor'; AccessRisk = 'SystemFileAcl' }; Pattern = 'Mode' }
      @{ Case = 'a file ACL without path'; Meta = @{ Name = 'F'; Description = 'd'; Type = 'FileSecurity'; Path = ''; Mode = 0; ExpectedValue = 'D:(A;;FA;;;SY)'; ComparisonMethod = 'SecurityDescriptor'; AccessRisk = 'SystemFileAcl' }; Pattern = 'Path' }
      @{ Case = 'a component without the IrreversibleRemoval risk'; Meta = @{ Name = 'W'; Description = 'd'; Type = 'WindowsComponent'; Kind = 'Capability'; Pattern = 'App.Support.QuickAssist*'; ExpectedValue = 'Absent'; ComparisonMethod = 'Absent' }; Pattern = 'IrreversibleRemoval' }
      @{ Case = 'an unknown component kind'; Meta = @{ Name = 'W'; Description = 'd'; Type = 'WindowsComponent'; Kind = 'Driver'; ExpectedValue = 'Absent'; ComparisonMethod = 'Absent'; AccessRisk = 'IrreversibleRemoval' }; Pattern = 'componente' }
      @{ Case = 'a kind with the method of another kind'; Meta = @{ Name = 'W'; Description = 'd'; Type = 'WindowsComponent'; Kind = 'OptionalFeature'; ExpectedValue = 'Absent'; ComparisonMethod = 'Absent'; AccessRisk = 'IrreversibleRemoval' }; Pattern = 'KeepOnly' }
      @{ Case = 'an app removal without pattern'; Meta = @{ Name = 'W'; Description = 'd'; Type = 'WindowsComponent'; Kind = 'AppxPackage'; ExpectedValue = 'Absent'; ComparisonMethod = 'Absent'; AccessRisk = 'IrreversibleRemoval' }; Pattern = 'Pattern' }
      @{ Case = 'a keep list with an empty name'; Meta = @{ Name = 'W'; Description = 'd'; Type = 'WindowsComponent'; Kind = 'OptionalFeature'; ExpectedValue = @('NetFx4-AdvSrvs', ''); ComparisonMethod = 'KeepOnly'; AccessRisk = 'IrreversibleRemoval' }; Pattern = 'lista' }
      @{ Case = 'a subcategory GUID without braces'; Meta = @{ Name = 'A'; Description = 'd'; Type = 'AuditSubcategory'; SubcategoryGuid = '0CCE9215-69AE-11D9-BED3-505054503030'; ExpectedValue = 'Success'; ComparisonMethod = 'AuditSetting' }; Pattern = 'SubcategoryGuid' }
      @{ Case = 'an unknown audit setting'; Meta = @{ Name = 'A'; Description = 'd'; Type = 'AuditSubcategory'; SubcategoryGuid = '{0CCE9215-69AE-11D9-BED3-505054503030}'; ExpectedValue = 'Always'; ComparisonMethod = 'AuditSetting' }; Pattern = 'auditoría' }
      @{ Case = 'a new type without description'; Meta = @{ Name = 'A'; Type = 'AuditSubcategory'; SubcategoryGuid = '{0CCE9215-69AE-11D9-BED3-505054503030}'; ExpectedValue = 'Success'; ComparisonMethod = 'AuditSetting' }; Pattern = 'Description' }
      @{ Case = 'RequireExistingKey that is not a boolean'; Meta = @{ Type = 'Registry'; Path = 'HKLM:\SYSTEM\X'; ValueKind = 'DWord'; ComparisonMethod = 'AllowedValues'; AllowedValues = @(4); RequireExistingKey = 'yes' }; Pattern = 'RequireExistingKey' }
      @{ Case = 'RequireExistingKey on a service policy'; Meta = @{ Type = 'Service'; RequireExistingKey = $true }; Pattern = 'Registry' }
      @{ Case = 'RequireExistingKey on a setting of the users'; Meta = @{ Type = 'Registry'; Path = 'HKCU:\Software\X'; ValueKind = 'DWord'; ComparisonMethod = 'AllowedValues'; AllowedValues = @(1); RequireExistingKey = $true }; Pattern = 'HKCU' }
    ) {
      $problemList = Test-PolicyDefinitionSchema -PolicyMeta ([PSCustomObject]$Meta)
      $problems = @($problemList)
      $problems.Count | Should -BeGreaterThan 0
      ($problems -join ' ') | Should -Match $Pattern
    }

    It 'accepts RequireExistingKey on a machine registry policy' {
      $meta = [PSCustomObject]@{ Name = 'R'; Type = 'Registry'; Path = 'HKLM:\SYSTEM\CurrentControlSet\Services\X'; ValueKind = 'DWord'; ComparisonMethod = 'AllowedValues'; AllowedValues = @(4); RequireExistingKey = $true }
      $problemList = Test-PolicyDefinitionSchema -PolicyMeta $meta
      @($problemList) | Should -BeNullOrEmpty
    }

    It 'needs a restart for an optional feature, unless the definition says otherwise' {
      Get-PolicyRequiresRestart -PolicyMeta ([PSCustomObject]@{ Type = 'WindowsComponent'; Kind = 'OptionalFeature' }) | Should -BeTrue
      Get-PolicyRequiresRestart -PolicyMeta ([PSCustomObject]@{ Type = 'WindowsComponent'; Kind = 'AppxPackage' }) | Should -BeFalse
      Get-PolicyRequiresRestart -PolicyMeta ([PSCustomObject]@{ Type = 'WindowsComponent'; Kind = 'OptionalFeature'; RequiresRestart = $false }) | Should -BeFalse
      Get-PolicyRequiresRestart -PolicyMeta ([PSCustomObject]@{ Type = 'AuditSubcategory' }) | Should -BeFalse
    }

    It 'gives the Spanish text of an audit setting from <Case>' -ForEach @(
      @{ Case = 'its number'; Value = 3; Text = 'Aciertos y errores' }
      @{ Case = 'its word'; Value = 'Failure'; Text = 'Errores' }
      @{ Case = 'its text (idempotent)'; Value = 'Aciertos'; Text = 'Aciertos' }
      @{ Case = 'no auditing'; Value = 0; Text = 'Sin auditoría' }
    ) {
      Get-PolicySchemaAuditText $Value | Should -BeExactly $Text
    }

    It 'gives no audit text for a value that is not a setting' {
      Get-PolicySchemaAuditText 7 | Should -BeNullOrEmpty
      Get-PolicySchemaAuditText 'Always' | Should -BeNullOrEmpty
      Get-PolicySchemaAuditText $null | Should -BeNullOrEmpty
    }

    It 'shows the values of the new types as the reports do' {
      $absent = [PSCustomObject]@{ ComparisonMethod = 'Absent' }
      ConvertTo-PolicySchemaDisplayValue -PolicyMeta $absent -Value 'Absent' -Role Expected | Should -BeExactly '(ninguno)'
      ConvertTo-PolicySchemaDisplayValue -PolicyMeta $absent -Value @() -Role Current -AsText | Should -BeExactly '(ninguno)'
      ConvertTo-PolicySchemaDisplayValue -PolicyMeta $absent -Value @('Microsoft.BingNews', 'Microsoft.BingWeather') -Role Current -AsText | Should -BeExactly 'Microsoft.BingNews, Microsoft.BingWeather'
      $keep = [PSCustomObject]@{ ComparisonMethod = 'KeepOnly' }
      ConvertTo-PolicySchemaDisplayValue -PolicyMeta $keep -Value @('NetFx4-AdvSrvs') -Role Expected -AsText | Should -BeExactly 'Solo: NetFx4-AdvSrvs'
      $audit = [PSCustomObject]@{ ComparisonMethod = 'AuditSetting' }
      ConvertTo-PolicySchemaDisplayValue -PolicyMeta $audit -Value 'Success' -Role Current | Should -BeExactly 'Aciertos'
      # Other methods keep their values
      $sddl = [PSCustomObject]@{ ComparisonMethod = 'SecurityDescriptor' }
      ConvertTo-PolicySchemaDisplayValue -PolicyMeta $sddl -Value $script:SchemaSddl -Role Current | Should -BeExactly $script:SchemaSddl
      $list = ConvertTo-PolicySchemaDisplayValue -PolicyMeta ([PSCustomObject]@{ ComparisonMethod = 'PrivilegeSet' }) -Value @('*S-1-5-32-544') -Role Expected
      ($list -is [System.Array]) | Should -BeTrue
    }

    It 'puts the fields of the new types after the identification of the policy' {
      $file = Join-Path $TestDrive 'Audit_Logon.psd1'
      Set-Content -LiteralPath $file -Encoding UTF8 -Value "@{ ExpectedValue = 'Success'; ComparisonMethod = 'AuditSetting'; SubcategoryGuid = '{0CCE9215-69AE-11D9-BED3-505054503030}'; Type = 'AuditSubcategory'; Description = 'd'; Name = 'Audit_Logon' }"
      $meta = Import-PolicyDefinition -Path $file
      @($meta.PSObject.Properties.Name)[0..4] | Should -Be @('Name', 'Description', 'Type', 'SubcategoryGuid', 'ComparisonMethod')
      Remove-Item -LiteralPath $file
    }
  }

  Describe 'Exceptions of the policy types added in 3.0.0' {
    BeforeAll {
      function New-NewTypeExceptionConfig {
        param([hashtable]$Entry)
        return [PSCustomObject]@{ PolicyExceptions = @{ P = @{ X = $Entry } } }
      }
    }

    It 'replaces the keep list of optional features, also with a single feature' {
      $meta = [PSCustomObject]@{ Name = 'X'; Type = 'WindowsComponent'; Kind = 'OptionalFeature'; ExpectedValue = @('NetFx4-AdvSrvs'); ComparisonMethod = 'KeepOnly' }
      Resolve-PolicyException -ProfileName 'P' -PolicyMeta $meta -Config (New-NewTypeExceptionConfig @{ Justification = 'Lo necesita IIS'; Value = 'IIS-WebServer' })
      ($meta.ExpectedValue -is [System.Array]) | Should -BeTrue
      @($meta.ExpectedValue) | Should -Be @('IIS-WebServer')
    }

    It 'accepts another audit setting and another DACL' {
      $audit = [PSCustomObject]@{ Name = 'X'; Type = 'AuditSubcategory'; SubcategoryGuid = '{0CCE9215-69AE-11D9-BED3-505054503030}'; ExpectedValue = 'Success'; ComparisonMethod = 'AuditSetting' }
      Resolve-PolicyException -ProfileName 'P' -PolicyMeta $audit -Config (New-NewTypeExceptionConfig @{ Justification = 'j'; Value = 'SuccessAndFailure' })
      $audit.ExpectedValue | Should -Be 'SuccessAndFailure'
      $file = [PSCustomObject]@{ Name = 'X'; Type = 'FileSecurity'; Path = 'C:\x'; Mode = 2; ExpectedValue = 'D:(A;;FA;;;SY)'; ComparisonMethod = 'SecurityDescriptor' }
      Resolve-PolicyException -ProfileName 'P' -PolicyMeta $file -Config (New-NewTypeExceptionConfig @{ Justification = 'j'; Value = 'D:(A;;FA;;;SY)(A;;0x1200a9;;;BU)' })
      $file.ExpectedValue | Should -Be 'D:(A;;FA;;;SY)(A;;0x1200a9;;;BU)'
    }

    It 'declares a justified exception of a removal when it has no Value' {
      $meta = [PSCustomObject]@{ Name = 'X'; Type = 'WindowsComponent'; Kind = 'AppxPackage'; Pattern = 'Microsoft.Xbox*'; ExpectedValue = 'Absent'; ComparisonMethod = 'Absent' }
      Resolve-PolicyException -ProfileName 'P' -PolicyMeta $meta -Config (New-NewTypeExceptionConfig @{ Justification = 'Equipo de formación' })
      $meta.Exception.HasValue | Should -BeFalse
      $meta.ExpectedValue | Should -Be 'Absent'
    }

    It 'throws when <Case>' -ForEach @(
      @{ Case = 'a removal gets a value'; Meta = @{ Name = 'X'; Type = 'WindowsComponent'; Kind = 'AppxPackage'; ExpectedValue = 'Absent'; ComparisonMethod = 'Absent' }; Entry = @{ Justification = 'j'; Value = 'Present' }; Pattern = 'sin ''Value''' }
      @{ Case = 'a keep list has an empty name'; Meta = @{ Name = 'X'; Type = 'WindowsComponent'; Kind = 'OptionalFeature'; ExpectedValue = @('A'); ComparisonMethod = 'KeepOnly' }; Entry = @{ Justification = 'j'; Value = @('A', ' ') }; Pattern = 'lista' }
      @{ Case = 'an unknown audit setting'; Meta = @{ Name = 'X'; Type = 'AuditSubcategory'; ExpectedValue = 'Success'; ComparisonMethod = 'AuditSetting' }; Entry = @{ Justification = 'j'; Value = 3 }; Pattern = 'SuccessAndFailure' }
      @{ Case = 'a value that is not a DACL'; Meta = @{ Name = 'X'; Type = 'FileSecurity'; ExpectedValue = 'D:(A;;FA;;;SY)'; ComparisonMethod = 'SecurityDescriptor' }; Entry = @{ Justification = 'j'; Value = 'O:SY' }; Pattern = 'SDDL' }
    ) {
      { Resolve-PolicyException -ProfileName 'P' -PolicyMeta ([PSCustomObject]$Meta) -Config (New-NewTypeExceptionConfig $Entry) } | Should -Throw -ExpectedMessage "*$Pattern*"
    }
  }

  Describe 'Legacy and Notice of a profile manifest' {
    It 'writes Legacy and Notice after the Baseline and before the groups' {
      $text = ConvertTo-ProfileManifestJson -Name 'P' -Baseline ([PSCustomObject]@{ Guide = 'CCN-STIC-599AB23' }) -Legacy $true -Notice 'Perfil de la guía anterior.' -Groups @([PSCustomObject]@{ Name = 'G1'; Policies = @('A') })
      $text | Should -Match '(?s)"Baseline".*"Legacy": true,\r\n  "Notice": "Perfil de la guía anterior.",\r\n  "Groups"'
    }

    It 'leaves out Legacy when it is false and Notice when it is empty' {
      $text = ConvertTo-ProfileManifestJson -Name 'P' -Legacy $false -Notice '' -Groups @()
      $text | Should -Not -Match 'Legacy'
      $text | Should -Not -Match 'Notice'
    }

    It 'reads the header fields of a manifest to write them again' {
      $manifest = '{ "Name": "P", "Legacy": true, "Notice": " Aviso ", "Groups": [] }' | ConvertFrom-Json
      $header = Get-ProfileManifestHeaderFields -Manifest $manifest -DefaultName 'Carpeta'
      $header.Name | Should -Be 'P'
      $header.Legacy | Should -BeTrue
      $header.Notice | Should -Be 'Aviso'
      $empty = Get-ProfileManifestHeaderFields -Manifest $null -DefaultName 'Carpeta'
      $empty.Name | Should -Be 'Carpeta'
      $empty.Legacy | Should -BeFalse
      $empty.Notice | Should -Be ''
    }
  }
}
