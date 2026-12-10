###############################################################################
# AccountRename.Tests.ps1
# Pester 5+ tests for the Custom policies Accounts_RenameAdministrator and
# Accounts_RenameGuest (group OP_ACC_5). The account helpers are mocked:
# nothing is read from or changed on the computer.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery { . (Join-Path $PSScriptRoot 'TestHelpers.ps1'); Import-WinEnsForTest }

InModuleScope WinEns {
  Describe '<PolicyName>' -ForEach @(
    @{ PolicyName = 'Accounts_RenameAdministrator'; Rid = 500; KeyName = 'AdministratorAccountName'; OtherKeyName = 'GuestAccountName'; DefaultName = 'Administrador'; EnglishName = 'Administrator' }
    @{ PolicyName = 'Accounts_RenameGuest'; Rid = 501; KeyName = 'GuestAccountName'; OtherKeyName = 'AdministratorAccountName'; DefaultName = 'Invitado'; EnglishName = 'Guest' }
  ) {
    BeforeAll {
      Reset-WinEnsState
      foreach ($command in @('Rename-LocalUser', 'Get-LocalUser')) {
        if (-not (Get-Command -Name $command -ErrorAction SilentlyContinue)) {
          Set-Item -Path "Function:\global:$command" -Value { param([Parameter(ValueFromRemainingArguments = $true)]$Rest) }
        }
      }
      # The policy is dot-sourced in the scope of the module, as Invoke-Group does
      . (Join-Path (Get-WinEnsRoot) "Policies\OP_ACC_5\$PolicyName.ps1")
      $PolicyInfo = [PSCustomObject]@{ Name = $PolicyName }
      $GroupName = 'OP_ACC_5'
      $Script:DomainSid = 'S-1-5-21-1-2-3'
      $Script:BuiltinSid = "$($Script:DomainSid)-$Rid"
    }

    AfterAll {
      $script:Info = $null
      $script:Config = $null
    }

    BeforeEach {
      $script:Info = [PSCustomObject]@{ Action = 'Set'; ManualActions = @() }
      $script:Config = @{ AdministratorAccountName = ''; GuestAccountName = '' }
      $PolicyMeta.PSObject.Properties.Remove('RestoreUnavailable')
      $PolicyMeta.PSObject.Properties.Remove('RestoreUnavailableReason')
      $Script:LocalAccounts = @(
        [PSCustomObject]@{ Sid = $Script:BuiltinSid; Name = $DefaultName; Enabled = $false }
        [PSCustomObject]@{ Sid = "$($Script:DomainSid)-1001"; Name = 'ana'; Enabled = $true }
      )
      $Script:Renamed = New-Object System.Collections.Generic.List[string]
      Mock Get-AccountRenameLocalAccount { $Script:LocalAccounts | ForEach-Object { $_.PSObject.Copy() } }
      Mock Get-AccountRenameLocalGroupName { 'Administradores'; 'Usuarios' }
      Mock Get-AccountRenameUsage { @{} }
      Mock Set-AccountRenameName {
        $Script:Renamed.Add("$Sid=$NewName")
        ($Script:LocalAccounts | Where-Object { $_.Sid -eq $Sid }).Name = $NewName
      }
      Mock Rename-LocalUser { throw 'Rename-LocalUser no se debe llamar en las pruebas' }
      Mock Get-LocalUser { throw 'Get-LocalUser no se debe llamar en las pruebas' }
      Mock Get-WinEnsLocalAccount { throw 'Las cuentas no se deben leer del equipo en las pruebas' }
      Mock Show-TableRow { }
      Mock Show-Warning { }
      Mock Show-Info { }
      Mock Save-Backup { }
      Mock Save-GlobalInfo { }
      Mock Add-ManualAction { }
    }

    It 'takes the expected name from the configuration key, never from the policy' {
      $PolicyMeta.ConfigValueKey | Should -Be $KeyName
      $PolicyMeta.AccountRid | Should -Be $Rid
    }

    Context 'Without a configured name' {
      It 'does not comply with the default name (<DefaultName> / <EnglishName>, any case), and only reports a manual action' {
        foreach ($defaultValue in @($DefaultName, $EnglishName.ToUpperInvariant())) {
          $Script:LocalAccounts[0].Name = $defaultValue
          Initialize-Policy
          $PolicyMeta.IsValid | Should -BeFalse
          $PolicyMeta.ManualActionOnly | Should -BeTrue
          $PolicyMeta.ManualActionReason | Should -BeLike "Indica un nombre en config.json ($KeyName)*"
        }
        Set-Policy
        $Script:Renamed | Should -BeNullOrEmpty
      }

      It 'complies with any other name' {
        $Script:LocalAccounts[0].Name = 'cuenta-local-7'
        Initialize-Policy
        $PolicyMeta.IsValid | Should -BeTrue
        $PolicyMeta.RequiresManualAction | Should -BeFalse
      }
    }

    Context 'With a configured name' {
      It 'renames the account found by its RID, whatever its current name' {
        $script:Config[$KeyName] = 'cuenta-nueva'
        Initialize-Policy
        $PolicyMeta.IsValid | Should -BeFalse
        $PolicyMeta.ManualActionOnly | Should -BeFalse
        $PolicyMeta.SetNotice | Should -Match 'cuenta-nueva'
        Set-Policy
        $Script:Renamed | Should -Be @("$($Script:BuiltinSid)=cuenta-nueva")
        Assert-Policy | Should -BeTrue
      }

      It 'complies when the account already has the configured name (without case)' {
        $script:Config[$KeyName] = 'Cuenta-Nueva'
        $Script:LocalAccounts[0].Name = 'cuenta-nueva'
        Initialize-Policy
        $PolicyMeta.IsValid | Should -BeTrue
      }

      It 'reports a manual action and renames nothing when the configured name <Case>' -ForEach @(
        @{ Case = 'is too long'; NewName = 'nombre-demasiado-largo-21'; Pattern = '20 caracteres' }
        @{ Case = 'has forbidden characters'; NewName = 'admin@local'; Pattern = 'no permitidos' }
        @{ Case = 'belongs to another account'; NewName = 'ANA'; Pattern = 'otra cuenta' }
        @{ Case = 'belongs to a group'; NewName = 'usuarios'; Pattern = 'grupo' }
      ) {
        $script:Config[$KeyName] = $NewName
        Initialize-Policy
        $PolicyMeta.ManualActionOnly | Should -BeTrue
        $PolicyMeta.ManualActionReason | Should -Match $Pattern
        Set-Policy
        $Script:Renamed | Should -BeNullOrEmpty
      }

      It 'reports a manual action when both built-in accounts get the same name' {
        $script:Config[$KeyName] = 'cuenta-x'
        $script:Config[$OtherKeyName] = 'CUENTA-X'
        Initialize-Policy
        $PolicyMeta.ManualActionReason | Should -Match $OtherKeyName
        Set-Policy
        $Script:Renamed | Should -BeNullOrEmpty
      }

      It 'never renames an account used by a service, a task or the automatic logon' {
        $script:Config[$KeyName] = 'cuenta-nueva'
        Mock Get-AccountRenameUsage { @{ $Script:BuiltinSid = "se usa en el servicio 'Copia'" } }
        Initialize-Policy
        $PolicyMeta.ManualActionReason | Should -Match "servicio 'Copia'"
        Set-Policy
        $Script:Renamed | Should -BeNullOrEmpty
      }

      It 'never renames when the use of the account cannot be checked' {
        $script:Config[$KeyName] = 'cuenta-nueva'
        Mock Get-AccountRenameUsage { throw 'RPC no disponible' }
        Initialize-Policy
        $PolicyMeta.ManualActionOnly | Should -BeTrue
        Set-Policy
        $Script:Renamed | Should -BeNullOrEmpty
      }

      It 'only checks how the account is used when the profile is applied' {
        $script:Config[$KeyName] = 'cuenta-nueva'
        $script:Info.Action = 'Test'
        Initialize-Policy
        Should -Invoke Get-AccountRenameUsage -Times 0 -Exactly
        $PolicyMeta.IsValid | Should -BeFalse
      }
    }

    It 'reports a manual action when the built-in account does not exist' {
      $Script:LocalAccounts = @($Script:LocalAccounts[1])
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeFalse
      $PolicyMeta.ManualActionReason | Should -Match "RID $Rid"
    }

    Context 'Backup and restore' {
      It 'restores the original name by SID after a JSON round trip' {
        $script:Config[$KeyName] = 'cuenta-nueva'
        Initialize-Policy
        $Backup = @{}
        Backup-Policy
        $Backup[$PolicyName].Sid | Should -Be $Script:BuiltinSid
        $Backup[$PolicyName].Name | Should -Be $DefaultName
        Set-Policy
        $script:Info.Action = 'Restore'
        $Backup = ConvertTo-HashtableRecursive ($Backup | ConvertTo-Json -Depth 10 | ConvertFrom-Json)
        Assert-Policy | Should -BeFalse
        Restore-Policy
        $Script:Renamed[$Script:Renamed.Count - 1] | Should -Be "$($Script:BuiltinSid)=$DefaultName"
        Assert-Policy | Should -BeTrue
      }

      It 'reports as not restorable an account that no longer exists' {
        $script:Info.Action = 'Restore'
        $Backup = @{ $PolicyName = @{ Format = 'AccountRename'; Sid = "S-1-5-21-9-9-9-$Rid"; Name = $DefaultName } }
        Assert-Policy | Should -BeFalse
        $PolicyMeta.RestoreUnavailable | Should -BeTrue
        Restore-Policy
        Should -Invoke Add-ManualAction -Times 1 -Exactly
        $Script:Renamed | Should -BeNullOrEmpty
      }

      It 'does not take the name of another account when restoring' {
        $script:Info.Action = 'Restore'
        $Script:LocalAccounts[0].Name = 'cuenta-nueva'
        $Backup = @{ $PolicyName = @{ Format = 'AccountRename'; Sid = $Script:BuiltinSid; Name = 'ana' } }
        Assert-Policy | Should -BeFalse
        $PolicyMeta.RestoreUnavailable | Should -BeTrue
        Restore-Policy
        $Script:Renamed | Should -BeNullOrEmpty
      }

      It 'refuses a backup of another account' {
        $script:Info.Action = 'Restore'
        $Backup = @{ $PolicyName = @{ Format = 'AccountRename'; Sid = "$($Script:DomainSid)-1001"; Name = 'ana' } }
        { Restore-Policy } | Should -Throw '*no válida*'
        $Script:Renamed | Should -BeNullOrEmpty
      }

      It 'has nothing to restore when the backup recorded no account' {
        $script:Info.Action = 'Restore'
        $Backup = @{ $PolicyName = @{ Format = 'AccountRename'; Sid = $null; Name = $null } }
        Assert-Policy | Should -BeTrue
        Restore-Policy
        $Script:Renamed | Should -BeNullOrEmpty
      }
    }
  }
}
