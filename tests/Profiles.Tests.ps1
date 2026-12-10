###############################################################################
# Profiles.Tests.ps1
# Pester 5+ tests that check the shipped policies (the shared catalog and the
# profiles' own files) against the engine's validators, so that a policy cannot
# be impossible to apply or to validate, and that check what each profile uses.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery { . (Join-Path $PSScriptRoot 'TestHelpers.ps1'); Import-WinEnsForTest }

InModuleScope WinEns {
  BeforeAll {
    Reset-WinEnsState

    # Inside the module, $script: is the module scope: the data of these tests use their own names, so that they do
    # not replace a variable of the module (such as RepoRoot, which Get-WinEnsRoot returns)
    $repoRoot = Get-WinEnsRoot
    $script:ShippedPolicyRoot = $repoRoot
    # Files that define policies: .psd1 (data policies) and .ps1 (Custom policies). The extension is compared,
    # because -Filter '*.ps1' would also match '*.ps1xml'
    $script:ShippedPolicyFiles = @(Get-ChildItem -Path (Join-Path $repoRoot 'Policies'), (Join-Path $repoRoot 'Profiles') -Recurse -File |
        Where-Object { $_.Extension -in @('.psd1', '.ps1') })

    # Loads the metadata of every policy file as the engine does, without config.json
    $script:ShippedPolicies = @(foreach ($file in $script:ShippedPolicyFiles) {
        $meta = Import-PolicyDefinition -Path $file.FullName
        if ($meta) {
          [PSCustomObject]@{ File = $file.FullName.Substring($repoRoot.Length + 1); Meta = $meta }
        }
      })

    # Policies each profile executes, as group/policy
    $script:ShippedProfileSets = @{}
    foreach ($dir in Get-ChildItem -Path (Join-Path $repoRoot 'Profiles') -Directory) {
      $list = Get-ProfilePolicyList -ProfilePath $dir.FullName
      $script:ShippedProfileSets[$dir.Name] = @($list.Scripts | ForEach-Object { "$($_.Group)/$($_.Policy)" })
    }

    $script:SupportedSecurityAreas = @('Privilege Rights', 'System Access', 'Event Audit', 'Registry Values', 'Kerberos Policy', 'System Log', 'Security Log', 'Application Log')
  }

  Describe 'Shipped policies' {
    It 'loads the policies' {
      $script:ShippedPolicies.Count | Should -BeGreaterThan 100
    }

    It 'use security areas supported by Invoke-SecurityTemplate' {
      $failures = $script:ShippedPolicies | Where-Object { $_.Meta.Type -eq 'Security' -and (Get-PropertyValue $_.Meta 'Area') -notin $script:SupportedSecurityAreas } |
        ForEach-Object { "$($_.File): '$(Get-PropertyValue $_.Meta 'Area')'" }
      $failures | Should -BeNullOrEmpty
    }

    It 'have security properties and expected values that can be written to a template' {
      $failures = $script:ShippedPolicies | Where-Object { $_.Meta.Type -eq 'Security' } | ForEach-Object {
        $expected = $_.Meta.ExpectedValue
        if (-not (Test-SecurityTemplateEntry -Property $_.Meta.Property -Value $expected)) { "$($_.File): '$($_.Meta.Property)' = '$expected'" }
      }
      $failures | Should -BeNullOrEmpty
    }

    It 'have numeric expected values within their bounds' {
      $failures = $script:ShippedPolicies | Where-Object { $_.Meta.Type -in @('Registry', 'Security') -and $_.Meta.ComparisonMethod -in @('LessOrEqual', 'GreaterOrEqual') } | ForEach-Object {
        $meta = $_.Meta
        $minimumValue = Get-PropertyValue $meta 'MinimumValue'
        $maximumValue = Get-PropertyValue $meta 'MaximumValue'
        if ($null -eq (ConvertTo-PolicyNumber $meta.ExpectedValue)) { "$($_.File): ExpectedValue '$($meta.ExpectedValue)' is not an integer" }
        elseif (-not (Test-PolicyNumericValue -Current $meta.ExpectedValue -Expected $meta.ExpectedValue -Method $meta.ComparisonMethod -MinimumValue $minimumValue -MaximumValue $maximumValue)) {
          "$($_.File): ExpectedValue '$($meta.ExpectedValue)' is outside its bounds"
        }
      }
      $failures | Should -BeNullOrEmpty
    }

    It 'have expected values among their allowed values' {
      $failures = $script:ShippedPolicies | Where-Object { $_.Meta.Type -in @('Registry', 'Security') -and $_.Meta.ComparisonMethod -eq 'AllowedValues' } |
        Where-Object {
          # Assigned first: Get-PropertyValue returns an array as a whole
          $allowedValues = Get-PropertyValue $_.Meta 'AllowedValues'
          $allowedValues -notcontains $_.Meta.ExpectedValue
        } |
        ForEach-Object { "$($_.File): '$($_.Meta.ExpectedValue)' not in AllowedValues" }
      $failures | Should -BeNullOrEmpty
    }

    It 'have valid service start types' {
      $failures = $script:ShippedPolicies | Where-Object { $_.Meta.Type -eq 'Service' -and $null -eq (ConvertTo-ServiceStartValue $_.Meta.ExpectedValue) } |
        ForEach-Object { "$($_.File): '$($_.Meta.ExpectedValue)'" }
      $failures | Should -BeNullOrEmpty
    }

    It 'have group and policy names that backups accept' {
      $failures = $script:ShippedPolicyFiles |
        Where-Object { -not (Test-SafeName $_.BaseName) -or -not (Test-SafeName $_.Directory.Name) -or -not (Test-SafeName $_.Directory.Parent.Name) } |
        ForEach-Object { $_.FullName }
      $failures | Should -BeNullOrEmpty
    }

    It 'tag the policies that can cut off Remote Desktop or the integration with the hypervisor' {
      $rdpServices = @('TermService', 'SessionEnv', 'UmRdpService')
      $vmServices = @('HvHost', 'vmicguestinterface', 'vmicheartbeat', 'vmickvpexchange', 'vmicrdv', 'vmicshutdown', 'vmictimesync', 'vmicvmsession', 'vmicvss')
      $failures = $script:ShippedPolicies | ForEach-Object {
        $meta = $_.Meta
        $accessRisk = Get-PropertyValue $meta 'AccessRisk'
        $expected = $null
        if ($meta.Type -eq 'Service' -and $meta.ServiceName -in $rdpServices -and (ConvertTo-ServiceStartValue $meta.ExpectedValue) -eq 4) { $expected = 'RemoteDesktop' }
        elseif ($meta.Type -eq 'Service' -and ($meta.ServiceName -in $vmServices -or $meta.ServiceName -like 'vmic*') -and (ConvertTo-ServiceStartValue $meta.ExpectedValue) -eq 4) { $expected = 'VirtualMachine' }
        elseif ($meta.Type -eq 'Security' -and $meta.Property -eq 'SeDenyRemoteInteractiveLogonRight' -and @($meta.ExpectedValue).Count -gt 0) { $expected = 'RemoteDesktop' }
        elseif ($meta.Type -eq 'Security' -and $meta.Property -eq 'SeRemoteInteractiveLogonRight' -and @($meta.ExpectedValue).Count -eq 0) { $expected = 'RemoteDesktop' }
        elseif ($meta.Type -eq 'Registry' -and $meta.Property -eq 'LimitBlankPasswordUse' -and $meta.ExpectedValue -eq 1) { $expected = 'RemoteDesktop' }
        # Sign-in of Microsoft and Microsoft Entra ID accounts, and mobile broadband adapters (Phase B, finding 145)
        elseif ($meta.Type -eq 'Service' -and $meta.ServiceName -in @('wlidsvc', 'cloudidsvc') -and (ConvertTo-ServiceStartValue $meta.ExpectedValue) -eq 4) { $expected = 'MicrosoftAccount' }
        elseif ($meta.Type -eq 'Service' -and $meta.ServiceName -eq 'WwanSvc' -and (ConvertTo-ServiceStartValue $meta.ExpectedValue) -eq 4) { $expected = 'MobileBroadband' }
        if ($expected -and $accessRisk -ne $expected) { "$($_.File): AccessRisk should be '$expected'" }
        if ($accessRisk -and $accessRisk -notin @('RemoteDesktop', 'RemoteAccess', 'VirtualMachine', 'MicrosoftAccount', 'MobileBroadband', 'IrreversibleRemoval', 'SystemFileAcl')) { "$($_.File): unknown AccessRisk '$accessRisk'" }
      }
      $failures | Should -BeNullOrEmpty
    }

    It 'pass the schema of the policy definitions (types, comparison methods, value types, closed sets)' {
      $failures = foreach ($policy in $script:ShippedPolicies) {
        # The list is assigned before @(), because the function returns it as one object
        $problemList = Test-PolicyDefinitionSchema -PolicyMeta $policy.Meta
        $problems = @($problemList)
        if ($problems.Count -gt 0) { "$($policy.File): $($problems -join ' ')" }
      }
      $failures | Should -BeNullOrEmpty
    }

    It 'list in each profile manifest every policy of the profile (run tools\Update-Manifests.ps1 otherwise)' {
      $failures = foreach ($dir in Get-ChildItem -Path (Join-Path $script:ShippedPolicyRoot 'Profiles') -Directory) {
        $list = Get-ProfilePolicyList -ProfilePath $dir.FullName
        $unlistedList = Get-ProfileUnlistedPolicy -List $list
        @($unlistedList) | ForEach-Object { "$($dir.Name): $_" }
      }
      $failures | Should -BeNullOrEmpty
    }

    It 'keep each profile manifest in the format that tools\Update-Manifests.ps1 writes (two spaces, UTF-8 with BOM, CRLF)' {
      $failures = foreach ($dir in Get-ChildItem -Path (Join-Path $script:ShippedPolicyRoot 'Profiles') -Directory) {
        $path = Join-Path $dir.FullName 'profile.manifest.json'
        $bytes = [System.IO.File]::ReadAllBytes($path)
        $hasBom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
        # The same text that Sync-ProfileManifestFile would write
        $list = Get-ProfilePolicyList -ProfilePath $dir.FullName
        $header = Get-ProfileManifestHeaderFields -Manifest $list.Manifest -DefaultName $dir.Name
        $expected = ConvertTo-ProfileManifestJson -Name $header.Name -Baseline $header.Baseline -Legacy $header.Legacy -Notice $header.Notice -Groups @($list.Listed)
        $text = [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8).TrimStart([char]0xFEFF)
        if (-not $hasBom -or $text -cne $expected) { $dir.Name }
      }
      $failures | Should -BeNullOrEmpty
    }

    It 'name the measure of Annex II of the ENS (RD 311/2022) that each policy implements' {
      $measures = @('op.acc.1', 'op.acc.2', 'op.acc.3', 'op.acc.4', 'op.acc.5', 'op.acc.6', 'op.exp.1', 'op.exp.2', 'op.exp.3', 'op.exp.4', 'op.exp.5', 'op.exp.6', 'op.exp.7', 'op.exp.8', 'op.exp.9', 'op.exp.10', 'mp.eq.1', 'mp.eq.2', 'mp.eq.3', 'mp.eq.4', 'mp.com.1', 'mp.com.2', 'mp.com.3', 'mp.com.4', 'mp.info.6', 'mp.si.2')
      $failures = $script:ShippedPolicies | Where-Object { (Get-PropertyValue $_.Meta 'EnsMeasure') -notin $measures } | ForEach-Object { "$($_.File): '$(Get-PropertyValue $_.Meta 'EnsMeasure')'" }
      $failures | Should -BeNullOrEmpty
    }

    It 'name each policy like its file' {
      $failures = $script:ShippedPolicies | Where-Object { $_.Meta.Name -ne [System.IO.Path]::GetFileNameWithoutExtension($_.File) } | ForEach-Object { $_.File }
      $failures | Should -BeNullOrEmpty
    }

    It 'give a policy the same ENS measure in every profile' {
      $failures = $script:ShippedPolicies | Group-Object { $_.Meta.Name } | ForEach-Object {
        $groupMeasures = @($_.Group | ForEach-Object { Get-PropertyValue $_.Meta 'EnsMeasure' } | Select-Object -Unique)
        if ($groupMeasures.Count -gt 1) { "$($_.Name): $($groupMeasures -join ', ')" }
      }
      $failures | Should -BeNullOrEmpty
    }

    It 'find every policy that a profile manifest lists, in the profile or in the catalog' {
      $failures = foreach ($dir in Get-ChildItem -Path (Join-Path $script:ShippedPolicyRoot 'Profiles') -Directory) {
        (Get-ProfilePolicyList -ProfilePath $dir.FullName).Missing | ForEach-Object { "$($dir.Name): $_" }
      }
      $failures | Should -BeNullOrEmpty
    }

    It 'only keep in the catalog policies that some profile uses' {
      $used = @($script:ShippedProfileSets.Values | ForEach-Object { $_ })
      $failures = Get-ChildItem -Path (Join-Path $script:ShippedPolicyRoot 'Policies') -Recurse -File | Where-Object { $_.Extension -in @('.psd1', '.ps1') } |
        ForEach-Object { "$($_.Directory.Name)/$($_.BaseName)" } | Where-Object { $_ -notin $used }
      $failures | Should -BeNullOrEmpty
    }

    It 'only replace a policy of the catalog with one of the same type and ENS measure' {
      $profileFiles = Get-ChildItem -Path (Join-Path $script:ShippedPolicyRoot 'Profiles') -Recurse -File | Where-Object { $_.Extension -in @('.psd1', '.ps1') }
      $failures = foreach ($file in $profileFiles) {
        # The policy of the catalog with the same name, whatever the extension of each file
        $shared = Find-PolicyFile -FolderPath (Join-Path $script:ShippedPolicyRoot "Policies\$($file.Directory.Name)") -PolicyName $file.BaseName
        if ($shared) {
          $own = Import-PolicyDefinition -Path $file.FullName
          $catalog = Import-PolicyDefinition -Path $shared
          if ($own.Type -ne $catalog.Type -or (Get-PropertyValue $own 'EnsMeasure') -ne (Get-PropertyValue $catalog 'EnsMeasure') -or $own.Name -ne $catalog.Name) { $file.FullName }
        }
      }
      $failures | Should -BeNullOrEmpty
    }

    It 'apply in each profile at least the policies of the profiles below it (<Lower> in <Higher>)' -ForEach @(
      @{ Lower = 'Media_Estandar'; Higher = 'Media_UsoOficial' }
      @{ Lower = 'Media_UsoOficial'; Higher = 'Alta_UsoOficial' }
      @{ Lower = 'Media_Estandar'; Higher = 'Alta_UsoOficial' }
    ) {
      # Both profiles must exist, or the comparison would pass without checking anything
      @($script:ShippedProfileSets[$Lower]).Count | Should -BeGreaterThan 0
      @($script:ShippedProfileSets[$Higher]).Count | Should -BeGreaterThan 0
      $script:ShippedProfileSets[$Lower] | Where-Object { $_ -notin $script:ShippedProfileSets[$Higher] } | Should -BeNullOrEmpty
    }

    It 'state the guide, category and information each profile follows' {
      $failures = foreach ($dir in Get-ChildItem -Path (Join-Path $script:ShippedPolicyRoot 'Profiles') -Directory) {
        $manifest = Get-Content -LiteralPath (Join-Path $dir.FullName 'profile.manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
        $baseline = Get-PropertyValue $manifest 'Baseline'
        $guide = Get-PropertyValue $baseline 'Guide'
        $category = Get-PropertyValue $baseline 'Category'
        $information = Get-PropertyValue $baseline 'Information'
        if (-not $baseline -or $guide -notmatch '\ACCN-STIC-' -or -not $category -or -not $information) { $dir.Name }
        elseif ((Get-PropertyValue $manifest 'Legacy') -eq $true) {
          # The profiles of the CCN-STIC-599AB23 are named after their category; the exact Baseline of ENS_599AB25 is
          # checked below
          if ($category -notin @('MEDIA', 'ALTA')) { "$($dir.Name): category $category" }
          elseif (-not $dir.Name.StartsWith($category, [System.StringComparison]::OrdinalIgnoreCase)) { "$($dir.Name): category $category" }
        }
      }
      $failures | Should -BeNullOrEmpty
    }
  }

  Describe 'Profile ENS_599AB25 (CCN-STIC-599AB25)' {
    BeforeAll {
      $ensProfilePath = Join-Path $script:ShippedPolicyRoot 'Profiles\ENS_599AB25'
      $script:EnsPolicyList = Get-ProfilePolicyList -ProfilePath $ensProfilePath
      $script:EnsManifestData = Get-Content -LiteralPath (Join-Path $ensProfilePath 'profile.manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    }

    It 'lists in its manifest only policies that exist (in the profile or in the catalog)' {
      @($script:EnsPolicyList.Scripts).Count | Should -BeGreaterThan 400
      @($script:EnsPolicyList.Missing) | Should -BeNullOrEmpty
    }

    It 'states the guide, category, information and edition it follows, and a notice' {
      $ensBaseline = Get-PropertyValue $script:EnsManifestData 'Baseline'
      Get-PropertyValue $ensBaseline 'Guide' | Should -BeExactly 'CCN-STIC-599AB25'
      Get-PropertyValue $ensBaseline 'Category' | Should -BeExactly 'BÁSICA, MEDIA y ALTA'
      Get-PropertyValue $ensBaseline 'Information' | Should -BeExactly 'ENS'
      Get-PropertyValue $ensBaseline 'Edition' | Should -BeExactly 'Cliente independiente'
      Get-PropertyValue $script:EnsManifestData 'Legacy' | Should -Not -Be $true
      "$(Get-PropertyValue $script:EnsManifestData 'Notice')".Trim() | Should -Not -BeNullOrEmpty
    }

    It 'references the CCN-STIC-599AB25 in every policy whose value comes from the guide' {
      $failures = foreach ($ensScript in $script:EnsPolicyList.Scripts) {
        $ensMeta = Import-PolicyDefinition -Path $ensScript.Path
        $ensSource = Get-PropertyValue $ensMeta 'Source'
        $ensReference = "$(Get-PropertyValue $ensMeta 'Reference')"
        if ($ensSource -ceq 'Guía' -and -not $ensReference.StartsWith('CCN-STIC-599AB25', [System.StringComparison]::Ordinal)) {
          "$($ensScript.Group)/$($ensScript.Policy): '$ensReference'"
        }
      }
      $failures | Should -BeNullOrEmpty
    }

    It 'marks the profiles of the CCN-STIC-599AB23 as legacy (<LegacyProfile>)' -ForEach @(
      @{ LegacyProfile = 'Media_Estandar' }
      @{ LegacyProfile = 'Media_UsoOficial' }
      @{ LegacyProfile = 'Alta_UsoOficial' }
    ) {
      $legacyManifest = Get-Content -LiteralPath (Join-Path $script:ShippedPolicyRoot "Profiles\$LegacyProfile\profile.manifest.json") -Raw -Encoding UTF8 | ConvertFrom-Json
      Get-PropertyValue $legacyManifest 'Legacy' | Should -Be $true
      Get-PropertyValue (Get-PropertyValue $legacyManifest 'Baseline') 'Guide' | Should -BeExactly 'CCN-STIC-599AB23'
    }
  }
}
