###############################################################################
# LegalNotice.Tests.ps1
# Pester 5+ tests for the legal notice policies, whose title and text can be
# set in config.json (LegalNoticeCaption and LegalNoticeText).
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery {
  . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
  Import-WinEnsForTest

  # Data policies are .psd1 files; a profile could also define them as .ps1
  $policyFolders = @((Join-Path $PSScriptRoot '..\Policies'), (Join-Path $PSScriptRoot '..\Profiles'))
  $files = Get-ChildItem -Path $policyFolders -Recurse -File -Filter 'Logon_LegalNotice*' | Where-Object { $_.Extension -in @('.psd1', '.ps1') } | ForEach-Object {
    @{ Path = $_.FullName; Name = $_.BaseName; ProfileName = $_.Directory.Parent.Name; Key = $(if ($_.BaseName -like '*Caption') { 'LegalNoticeCaption' } else { 'LegalNoticeText' }) }
  }
}

InModuleScope WinEns -Parameters @{ files = $files } {
  BeforeAll {
    Reset-WinEnsState
  }

  AfterAll {
    Reset-WinEnsState
  }

  Describe '<Name> (<ProfileName>)' -ForEach $files {
    It 'keeps any existing value and writes a generic one only when there is none, if nothing is configured' {
      $script:Config = [PSCustomObject]@{ EnforceMinimumPolicyValues = $false; LegalNoticeCaption = ''; LegalNoticeText = '' }
      $PolicyMeta = Import-PolicyDefinition -Path $Path -Config $script:Config
      $PolicyMeta.ComparisonMethod | Should -Be 'NotEmpty'
      $PolicyMeta.ExpectedValue | Should -Not -BeNullOrEmpty
      Test-RegistryPolicyCompliance -PolicyMeta $PolicyMeta -Value 'Texto de la organización' | Should -BeTrue
      Test-RegistryPolicyCompliance -PolicyMeta $PolicyMeta -Value '' | Should -BeFalse
    }

    It 'requires exactly the configured value' {
      $script:Config = [PSCustomObject]@{ EnforceMinimumPolicyValues = $false; LegalNoticeCaption = ''; LegalNoticeText = '' }
      $script:Config.$Key = '  Aviso de la organización: consulte la política de uso.  '
      $PolicyMeta = Import-PolicyDefinition -Path $Path -Config $script:Config
      $PolicyMeta.ExpectedValue | Should -Be 'Aviso de la organización: consulte la política de uso.'
      $PolicyMeta.SetNotice | Should -BeNullOrEmpty
      Test-RegistryPolicyCompliance -PolicyMeta $PolicyMeta -Value 'Aviso de la organización: consulte la política de uso.' | Should -BeTrue
      Test-RegistryPolicyCompliance -PolicyMeta $PolicyMeta -Value 'Otro texto' | Should -BeFalse
    }

    It 'accepts a text saved as a list of lines (REG_MULTI_SZ), with the shared comparison' {
      $script:Config = [PSCustomObject]@{ EnforceMinimumPolicyValues = $false; LegalNoticeCaption = ''; LegalNoticeText = '' }
      $PolicyMeta = Import-PolicyDefinition -Path $Path -Config $script:Config
      Test-PolicyCompliance -PolicyMeta $PolicyMeta -Value ([string[]]@('Texto de la organización', 'Segunda línea')) | Should -BeTrue
      Test-PolicyCompliance -PolicyMeta $PolicyMeta -Value ([string[]]@()) | Should -BeFalse
      Test-RegistryValueKindMatch -PolicyMeta $PolicyMeta -Kind 'MultiString' | Should -BeTrue
    }

    It 'works without a configuration (older config.json files)' {
      $script:Config = [PSCustomObject]@{ EnforceMinimumPolicyValues = $false }
      $PolicyMeta = Import-PolicyDefinition -Path $Path -Config $script:Config
      $PolicyMeta.ComparisonMethod | Should -Be 'NotEmpty'
    }
  }

  Describe 'Logon_LegalNoticeText' {
    It 'warns that the generic text should be customised when nothing is configured' {
      $script:Config = [PSCustomObject]@{ EnforceMinimumPolicyValues = $false; LegalNoticeText = '' }
      $PolicyMeta = Import-PolicyDefinition -Path (Join-Path (Get-WinEnsRoot) 'Policies\MP_EQ_2\Logon_LegalNoticeText.psd1') -Config $script:Config
      $PolicyMeta.SetNotice | Should -Match 'LegalNoticeText'
      $PolicyMeta.ExpectedValue | Should -Match 'protección de datos'
    }
  }
}
