###############################################################################
# LegalNotice.Tests.ps1
# Pester 5+ tests for the legal notice policies, whose title and text can be
# set in config.json (LegalNoticeCaption and LegalNoticeText).
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery {
  $policyFolders = @((Join-Path $PSScriptRoot '..\Policies'), (Join-Path $PSScriptRoot '..\Profiles'))
  $files = Get-ChildItem -Path $policyFolders -Recurse -Filter 'Logon_LegalNotice*.ps1' | ForEach-Object {
    @{ Path = $_.FullName; Name = $_.BaseName; ProfileName = $_.Directory.Parent.Name; Key = $(if ($_.BaseName -like '*Caption') { 'LegalNoticeCaption' } else { 'LegalNoticeText' }) }
  }
}

BeforeAll {
  . (Join-Path $PSScriptRoot '..\Modules\Utils.ps1')
  . (Join-Path $PSScriptRoot '..\Modules\PolicyExecutor.ps1')
}

AfterAll {
  Remove-Variable -Name Config -Scope Global -ErrorAction SilentlyContinue
}

Describe '<Name> (<ProfileName>)' -ForEach $files {
  It 'keeps any existing value and writes a generic one only when there is none, if nothing is configured' {
    $Global:Config = [PSCustomObject]@{ EnforceMinimumPolicyValues = $false; LegalNoticeCaption = ''; LegalNoticeText = '' }
    . $Path
    $PolicyMeta.ComparisonMethod | Should -Be 'NotEmpty'
    $PolicyMeta.ExpectedValue | Should -Not -BeNullOrEmpty
    Test-RegistryPolicyCompliance -PolicyMeta $PolicyMeta -Value 'Texto de la organización' | Should -BeTrue
    Test-RegistryPolicyCompliance -PolicyMeta $PolicyMeta -Value '' | Should -BeFalse
  }

  It 'requires exactly the configured value' {
    $Global:Config = [PSCustomObject]@{ EnforceMinimumPolicyValues = $false; LegalNoticeCaption = ''; LegalNoticeText = '' }
    $Global:Config.$Key = '  Aviso de la organización: consulte la política de uso.  '
    . $Path
    $PolicyMeta.ExpectedValue | Should -Be 'Aviso de la organización: consulte la política de uso.'
    $PolicyMeta.SetNotice | Should -BeNullOrEmpty
    Test-RegistryPolicyCompliance -PolicyMeta $PolicyMeta -Value 'Aviso de la organización: consulte la política de uso.' | Should -BeTrue
    Test-RegistryPolicyCompliance -PolicyMeta $PolicyMeta -Value 'Otro texto' | Should -BeFalse
  }

  It 'works without a configuration (older config.json files)' {
    $Global:Config = [PSCustomObject]@{ EnforceMinimumPolicyValues = $false }
    . $Path
    $PolicyMeta.ComparisonMethod | Should -Be 'NotEmpty'
  }
}

Describe 'Logon_LegalNoticeText' {
  It 'warns that the generic text should be customised when nothing is configured' {
    $Global:Config = [PSCustomObject]@{ EnforceMinimumPolicyValues = $false; LegalNoticeText = '' }
    . (Join-Path $PSScriptRoot '..\Policies\MP_EQ_2\Logon_LegalNoticeText.ps1')
    $PolicyMeta.SetNotice | Should -Match 'LegalNoticeText'
    $PolicyMeta.ExpectedValue | Should -Match 'protección de datos'
  }
}
