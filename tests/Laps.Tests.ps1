###############################################################################
# Laps.Tests.ps1
# Pester 5+ tests for the Custom policy LAPS_Configured (group OP_ACC_5): a
# check that never changes anything. The registry reads are mocked.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery { . (Join-Path $PSScriptRoot 'TestHelpers.ps1'); Import-WinEnsForTest }

InModuleScope WinEns {
  Describe 'LAPS_Configured' {
    BeforeAll {
      Reset-WinEnsState
      # The policy is dot-sourced in the scope of the module, as Invoke-Group does
      . (Join-Path (Get-WinEnsRoot) 'Policies\OP_ACC_5\LAPS_Configured.ps1')
      $PolicyInfo = [PSCustomObject]@{ Name = 'LAPS_Configured' }
      $GroupName = 'OP_ACC_5'
      $Script:LapsCsp = 'HKLM:\SOFTWARE\Microsoft\Policies\LAPS'
      $Script:LapsGpo = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\LAPS'
      $Script:LapsLegacy = 'HKLM:\SOFTWARE\Policies\Microsoft Services\AdmPwd'
    }

    AfterAll {
      $script:Info = $null
    }

    BeforeEach {
      $script:Info = [PSCustomObject]@{ Action = 'Set'; ManualActions = @() }
      $PolicyMeta.PSObject.Properties.Remove('NotApplicable')
      # Registry path -> values of the key ($null: the key does not exist)
      $Script:LapsKeys = @{}
      Mock Get-LapsRegistryValues { $Script:LapsKeys[$Path] }
      Mock Set-ItemProperty { throw 'La política no debe escribir en el registro' }
      Mock New-ItemProperty { throw 'La política no debe escribir en el registro' }
      Mock New-Item { throw 'La política no debe escribir en el registro' }
      Mock Show-TableRow { }
      Mock Show-Warning { }
      Mock Save-Backup { }
    }

    It 'applies only to computers joined to a domain or to Microsoft Entra ID' {
      $PolicyMeta.AppliesTo | Should -Be 'DomainOrEntraMember'
      $system = [PSCustomObject]@{ Version = [PSCustomObject]@{ Build = 26100; ProductType = 1 }; Management = [PSCustomObject]@{ Domain = ''; EntraJoined = $false } }
      Get-PolicyNotApplicableReason -PolicyMeta $PolicyMeta -System $system | Should -Be 'Sin efecto en equipo independiente'
      $system.Management.EntraJoined = $true
      Get-PolicyNotApplicableReason -PolicyMeta $PolicyMeta -System $system | Should -BeNullOrEmpty
      $system.Management = [PSCustomObject]@{ Domain = 'contoso.local'; EntraJoined = $false }
      Get-PolicyNotApplicableReason -PolicyMeta $PolicyMeta -System $system | Should -BeNullOrEmpty
    }

    It 'complies when the password is backed up (<Label>)' -ForEach @(
      @{ Label = 'CSP, Active Directory'; Root = 'HKLM:\SOFTWARE\Microsoft\Policies\LAPS'; Directory = 2 }
      @{ Label = 'directiva de grupo, Microsoft Entra ID'; Root = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\LAPS'; Directory = 1 }
    ) {
      $Script:LapsKeys[$Root] = @{ BackupDirectory = $Directory; PasswordAgeDays = 30 }
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeTrue
      $PolicyMeta.BackupDirectory | Should -Be $Directory
      $PolicyMeta.RequiresManualAction | Should -BeFalse
    }

    It 'uses only the first policy root that has settings (BackupDirectory missing there means disabled)' {
      $Script:LapsKeys[$Script:LapsCsp] = @{ PasswordAgeDays = 30 }
      $Script:LapsKeys[$Script:LapsGpo] = @{ BackupDirectory = 2 }
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeFalse
      $PolicyMeta.BackupDirectory | Should -Be 0
      $PolicyMeta.CurrentValue | Should -Match 'CSP'
    }

    It 'skips an empty policy root' {
      $Script:LapsKeys[$Script:LapsCsp] = @{}
      $Script:LapsKeys[$Script:LapsGpo] = @{ BackupDirectory = 2 }
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeTrue
    }

    It 'does not comply with BackupDirectory = 0, and only reports a manual action' {
      $Script:LapsKeys[$Script:LapsGpo] = @{ BackupDirectory = 0 }
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeFalse
      $PolicyMeta.ManualActionOnly | Should -BeTrue
      $PolicyMeta.ManualActionReason | Should -Match 'BackupDirectory'
    }

    It 'does not comply without any LAPS configuration' {
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeFalse
      $PolicyMeta.CurrentValue | Should -Match 'no está configurado'
    }

    It 'accepts legacy Microsoft LAPS, with a note' {
      $Script:LapsKeys[$Script:LapsLegacy] = @{ AdmPwdEnabled = 1 }
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeTrue
      $PolicyMeta.CurrentValue | Should -Match 'heredado'
    }

    It 'reports no manual action on a computer where it does not apply' {
      $PolicyMeta | Add-Member -NotePropertyName NotApplicable -NotePropertyValue 'Sin efecto en equipo independiente' -Force
      Initialize-Policy
      $PolicyMeta.RequiresManualAction | Should -BeFalse
      $PolicyMeta.ManualActionOnly | Should -BeFalse
    }

    It 'never changes anything' {
      Initialize-Policy
      Set-Policy
      $script:Info.Action = 'Restore'
      Restore-Policy
      Should -Invoke Set-ItemProperty -Times 0 -Exactly
      Should -Invoke New-ItemProperty -Times 0 -Exactly
      Should -Invoke New-Item -Times 0 -Exactly
    }
  }
}
