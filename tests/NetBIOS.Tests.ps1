###############################################################################
# NetBIOS.Tests.ps1
# Pester 5+ tests for the Custom policy NetBIOS_Disabled (group MP_COM_1).
# The registry helpers of the policy are mocked: nothing is read from or
# changed on the computer.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery { . (Join-Path $PSScriptRoot 'TestHelpers.ps1'); Import-WinEnsForTest }

InModuleScope WinEns {
  Describe 'NetBIOS_Disabled' {
    BeforeAll {
      Reset-WinEnsState
      # The policy is dot-sourced in the scope of the module, as Invoke-Group does
      . (Join-Path (Get-WinEnsRoot) 'Policies\MP_COM_1\NetBIOS_Disabled.ps1')
      $PolicyInfo = [PSCustomObject]@{ Name = 'NetBIOS_Disabled' }
      $GroupName = 'MP_COM_1'
      $Script:NicA = 'Tcpip_{11111111-1111-1111-1111-111111111111}'
      $Script:NicB = 'Tcpip_{22222222-2222-2222-2222-222222222222}'
      $Script:NicC = 'Tcpip_{33333333-3333-3333-3333-333333333333}'
    }

    AfterAll {
      $script:Info = $null
    }

    BeforeEach {
      $script:Info = [PSCustomObject]@{ Action = 'Set'; ManualActions = @() }
      $PolicyMeta.PSObject.Properties.Remove('RestoreUnavailable')
      $PolicyMeta.PSObject.Properties.Remove('RestoreUnavailableReason')
      # Interface -> { Exists; Value } (an interface missing from the table does not exist)
      $Script:NicOptions = [ordered]@{
        $Script:NicA = @{ Exists = $true; Value = 2 }
        $Script:NicB = @{ Exists = $false; Value = $null }
        $Script:NicC = @{ Exists = $true; Value = 1 }
      }
      $Script:NicChanges = New-Object System.Collections.Generic.List[string]
      Mock Get-NetBiosInterfaceName { , [string[]]@($Script:NicOptions.Keys) }
      Mock Get-NetBiosOption {
        if (-not $Script:NicOptions.Contains($Interface)) { return [PSCustomObject]@{ KeyExists = $false; Exists = $false; Value = $null } }
        $option = $Script:NicOptions[$Interface]
        [PSCustomObject]@{ KeyExists = $true; Exists = $option.Exists; Value = $option.Value }
      }
      Mock Set-NetBiosOption {
        $Script:NicChanges.Add("$Interface=$Value")
        $Script:NicOptions[$Interface] = @{ Exists = $true; Value = $Value }
      }
      Mock Remove-NetBiosOption {
        $Script:NicChanges.Add("$Interface=removed")
        $Script:NicOptions[$Interface] = @{ Exists = $false; Value = $null }
      }
      Mock Show-TableRow { }
      Mock Show-Warning { }
      Mock Show-Info { }
      Mock Save-Backup { }
      Mock Save-GlobalInfo { }
      Mock Add-ManualAction { }
    }

    It 'complies only when every interface has NetbiosOptions = 2' {
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeFalse
      $PolicyMeta.CurrentValue | Should -Match ([regex]::Escape($Script:NicB))
      $PolicyMeta.CurrentValue | Should -Match ([regex]::Escape($Script:NicC))
      $PolicyMeta.CurrentValue | Should -Not -Match ([regex]::Escape($Script:NicA))
      foreach ($name in @($Script:NicB, $Script:NicC)) { $Script:NicOptions[$name] = @{ Exists = $true; Value = 2 } }
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeTrue
    }

    It 'complies when there is no interface' {
      $Script:NicOptions.Clear()
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeTrue
      $PolicyMeta.CurrentValue | Should -Match 'No hay interfaces'
    }

    It 'only changes the interfaces that do not comply' {
      Initialize-Policy
      Set-Policy
      $Script:NicChanges | Should -Be @("$($Script:NicB)=2", "$($Script:NicC)=2")
      Assert-Policy | Should -BeTrue
    }

    It 'reads the interfaces again before changing them' {
      Initialize-Policy
      $Script:NicOptions['Tcpip_{44444444-4444-4444-4444-444444444444}'] = @{ Exists = $true; Value = 0 }
      Set-Policy
      $Script:NicChanges | Should -Contain 'Tcpip_{44444444-4444-4444-4444-444444444444}=2'
    }

    It 'backs up and restores each interface (value or no value) after a JSON round trip' {
      Initialize-Policy
      $Backup = @{}
      Backup-Policy
      Set-Policy
      $script:Info.Action = 'Restore'
      # Read back as the engine does: JSON, then nested hashtables
      $Backup = ConvertTo-HashtableRecursive ($Backup | ConvertTo-Json -Depth 10 | ConvertFrom-Json)
      Assert-Policy | Should -BeFalse
      $Script:NicChanges.Clear()
      Restore-Policy
      $Script:NicChanges | Should -Be @("$($Script:NicB)=removed", "$($Script:NicC)=1")
      Assert-Policy | Should -BeTrue
    }

    It 'restores a backup with a single interface (read back as a dictionary, not a list)' {
      $script:Info.Action = 'Restore'
      $Backup = @{ NetBIOS_Disabled = @{ Format = 'NetBIOS'; Interfaces = @{ Name = $Script:NicA; Exists = $true; Value = 0 } } }
      Restore-Policy
      $Script:NicChanges | Should -Be @("$($Script:NicA)=0")
    }

    It 'restores a value with the high bit set, saved as a negative number (<Case>)' -ForEach @(
      @{ Case = 'con signo, como lo guarda la herramienta'; Saved = -1 }
      @{ Case = 'sin signo'; Saved = 4294967295 }
    ) {
      $script:Info.Action = 'Restore'
      $Backup = @{ NetBIOS_Disabled = @{ Format = 'NetBIOS'; Interfaces = @(@{ Name = $Script:NicA; Exists = $true; Value = $Saved }) } }
      $entries = ConvertFrom-NetBiosBackup $Backup['NetBIOS_Disabled']
      $entries[0].Value | Should -BeExactly -1
    }

    It 'skips, with a warning, the interfaces that no longer exist' {
      $script:Info.Action = 'Restore'
      $Backup = @{ NetBIOS_Disabled = @{ Format = 'NetBIOS'; Interfaces = @(@{ Name = 'Tcpip_{99999999-9999-9999-9999-999999999999}'; Exists = $true; Value = 0 }) } }
      Assert-Policy | Should -BeTrue
      Restore-Policy
      $Script:NicChanges | Should -BeNullOrEmpty
      Should -Invoke Show-Warning -Times 1 -Exactly
    }

    It 'refuses an entry whose name is not an interface (<Case>)' -ForEach @(
      @{ Case = 'ruta'; Entry = @{ Name = '..\..\Lsa'; Exists = $true; Value = 0 } }
      @{ Case = 'sin Exists'; Entry = @{ Name = 'Tcpip_{11111111-1111-1111-1111-111111111111}'; Value = 0 } }
      @{ Case = 'valor de texto'; Entry = @{ Name = 'Tcpip_{11111111-1111-1111-1111-111111111111}'; Exists = $true; Value = 'x' } }
    ) {
      $script:Info.Action = 'Restore'
      $Backup = @{ NetBIOS_Disabled = @{ Format = 'NetBIOS'; Interfaces = @($Entry) } }
      { Restore-Policy } | Should -Throw '*no válida*'
      $Script:NicChanges | Should -BeNullOrEmpty
    }

    It 'reports as not restorable an original value that was not a DWORD' {
      $script:Info.Action = 'Restore'
      $Backup = @{ NetBIOS_Disabled = @{ Format = 'NetBIOS'; Interfaces = @(@{ Name = $Script:NicA; Exists = $true; Value = $null }) } }
      Assert-Policy | Should -BeFalse
      $PolicyMeta.RestoreUnavailable | Should -BeTrue
      Restore-Policy
      Should -Invoke Add-ManualAction -Times 1 -Exactly
      $Script:NicChanges | Should -BeNullOrEmpty
    }
  }
}
