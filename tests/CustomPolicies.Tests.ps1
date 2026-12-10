###############################################################################
# CustomPolicies.Tests.ps1
# Pester 5+ tests for the Custom policies Pwd_ExpireEnabled, Firewall,
# Antivirus and Update_Level (shared catalog), the account helpers of
# LocalAccounts.ps1 and the Set flow of Invoke-CustomPolicy. System cmdlets
# are mocked: nothing is read from or changed on the computer.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery {
  . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
  Import-WinEnsForTest

  # The shared catalog and the profiles' own files (ProfileName is 'Policies' for the catalog)
  $policyFolders = @((Join-Path $PSScriptRoot '..\Policies'), (Join-Path $PSScriptRoot '..\Profiles'))
  $find = { param($Name) Get-ChildItem -Path $policyFolders -Recurse -Filter "$Name.ps1" | ForEach-Object { @{ Path = $_.FullName; ProfileName = $_.Directory.Parent.Name } } }
  $pwdFiles = & $find 'Pwd_ExpireEnabled'
  $firewallFiles = & $find 'Firewall'
  $antivirusFiles = & $find 'Antivirus'
  $updateFiles = & $find 'Update_Level'
}

# The code inside InModuleScope cannot see the variables of BeforeDiscovery: the lists of files are passed as parameters
InModuleScope WinEns -Parameters @{ PwdFiles = $pwdFiles; FirewallFiles = $firewallFiles; AntivirusFiles = $antivirusFiles; UpdateFiles = $updateFiles } {
  BeforeAll {
    Reset-WinEnsState

    # Stubs for commands that may not exist in every edition (Pester can only mock existing commands)
    foreach ($name in @('Get-LocalUser', 'Get-ScheduledTask', 'Get-NetFirewallProfile', 'Set-NetFirewallProfile', 'Get-NetFirewallRule', 'Get-MpComputerStatus', 'Get-HotFix')) {
      if (-not (Get-Command -Name $name -ErrorAction SilentlyContinue)) {
        Set-Item -Path "Function:\global:$name" -Value { param([Parameter(ValueFromRemainingArguments = $true)]$Rest) }
      }
    }
  }

  Describe 'Pwd_ExpireEnabled (<ProfileName>)' -ForEach $PwdFiles {
    BeforeAll {
      . $Path
      $PolicyInfo = [PSCustomObject]@{ Name = 'Pwd_ExpireEnabled' }
      $GroupName = 'OP_ACC_5'
      $domain = 'S-1-5-21-1-2-3'
      # Module functions the policies call; the real ones need an open log, run JSON and backup file
      Mock Show-TableRow { }
      Mock Show-Warning { }
      Mock Show-Info { }
      Mock Save-Backup { }
    }

    BeforeEach {
      $script:Info = [PSCustomObject]@{ Action = 'Set' }
      $Script:Accounts = @(
        [PSCustomObject]@{ Sid = "$domain-500"; Name = 'Administrador'; Enabled = $true; NeverExpires = $true; PasswordAgeDays = 10; MaxPasswordAgeDays = 42 }
        [PSCustomObject]@{ Sid = "$domain-501"; Name = 'Invitado'; Enabled = $true; NeverExpires = $true; PasswordAgeDays = 0; MaxPasswordAgeDays = 42 }
        [PSCustomObject]@{ Sid = "$domain-503"; Name = 'DefaultAccount'; Enabled = $true; NeverExpires = $true; PasswordAgeDays = 0; MaxPasswordAgeDays = 42 }
        [PSCustomObject]@{ Sid = "$domain-504"; Name = 'WDAGUtilityAccount'; Enabled = $true; NeverExpires = $true; PasswordAgeDays = 0; MaxPasswordAgeDays = 42 }
        [PSCustomObject]@{ Sid = "$domain-1001"; Name = 'ana'; Enabled = $true; NeverExpires = $true; PasswordAgeDays = 90; MaxPasswordAgeDays = 42 }
        [PSCustomObject]@{ Sid = "$domain-1002"; Name = 'svc_backup'; Enabled = $true; NeverExpires = $true; PasswordAgeDays = 5; MaxPasswordAgeDays = 42 }
        [PSCustomObject]@{ Sid = "$domain-1003"; Name = 'msa'; Enabled = $true; NeverExpires = $true; PasswordAgeDays = 5; MaxPasswordAgeDays = 42 }
        [PSCustomObject]@{ Sid = "$domain-1004"; Name = 'off'; Enabled = $false; NeverExpires = $true; PasswordAgeDays = 5; MaxPasswordAgeDays = 42 }
        [PSCustomObject]@{ Sid = "$domain-1005"; Name = 'ok'; Enabled = $true; NeverExpires = $false; PasswordAgeDays = 5; MaxPasswordAgeDays = 42 }
      )
      $Script:Changed = New-Object System.Collections.Generic.List[string]
      Mock Get-PwdExpireLocalAccount { $Script:Accounts | ForEach-Object { $_.PSObject.Copy() } }
      Mock Set-PwdExpireNeverExpires {
        $Script:Changed.Add("$Name=$NeverExpires")
        ($Script:Accounts | Where-Object { $_.Name -eq $Name }).NeverExpires = $NeverExpires
      }
      Mock Get-CimInstance { @([PSCustomObject]@{ Name = 'BackupSvc'; StartName = '.\svc_backup' }, [PSCustomObject]@{ Name = 'Spooler'; StartName = 'LocalSystem' }) } -ParameterFilter { $ClassName -eq 'Win32_Service' }
      Mock Get-ScheduledTask { @() }
      Mock Get-LocalUser { @([PSCustomObject]@{ SID = "$domain-1003"; PrincipalSource = 'MicrosoftAccount' }, [PSCustomObject]@{ SID = "$domain-1001"; PrincipalSource = 'Local' }) }
      Mock Add-ManualAction { }
      Mock Get-PwdExpireAutoLogonUser { $null }
    }

    It 'ignores Guest, DefaultAccount, WDAGUtilityAccount and disabled accounts' {
      Initialize-Policy
      $PolicyMeta.Accounts.Name | Should -Not -Contain 'Invitado'
      $PolicyMeta.Accounts.Name | Should -Not -Contain 'DefaultAccount'
      $PolicyMeta.Accounts.Name | Should -Not -Contain 'WDAGUtilityAccount'
      $PolicyMeta.Accounts.Name | Should -Not -Contain 'off'
      $PolicyMeta.IsValid | Should -BeFalse
    }

    It 'never changes accounts used by services or linked to a Microsoft account, and reports them as a manual action' {
      Initialize-Policy
      $PolicyMeta.RequiresManualAction | Should -BeTrue
      $PolicyMeta.ManualActionReason | Should -Match 'svc_backup'
      $PolicyMeta.ManualActionReason | Should -Match 'msa'
      Set-Policy
      $Script:Changed | Should -Be @('Administrador=False')
      $PolicyMeta.ManualActionOnly | Should -BeFalse
    }

    It 'never makes a password expire immediately: the account is a manual action until the password is changed' {
      Initialize-Policy
      $PolicyMeta.CurrentValue | Where-Object { $_ -like 'ana*' } | Should -Match 'requiere acción manual'
      $PolicyMeta.ManualActionReason | Should -Match "'ana' \(la contraseña tiene 90 días.*caducaría de inmediato"
      $PolicyMeta.CurrentValue | Where-Object { $_ -like 'Administrador*' } | Should -Not -Match 'manual'
      Set-Policy
      $Script:Changed | Should -Not -Contain 'ana=False'
    }

    It 'reads the maximum password age again before changing anything' {
      Initialize-Policy
      # An earlier policy of the group lowers the maximum password age below the age of the Administrator password
      foreach ($a in $Script:Accounts) { $a.MaxPasswordAgeDays = 7 }
      Set-Policy
      $Script:Changed | Should -BeNullOrEmpty
      $PolicyMeta.ManualActionReason | Should -Match "'Administrador'"
      $PolicyMeta.ManualActionOnly | Should -BeTrue
    }

    It 'treats scheduled tasks that may use a stored password (<LogonType>) as using the account' -ForEach @(
      @{ LogonType = 'Password' }
      @{ LogonType = 'InteractiveOrPassword' }
    ) {
      Mock Get-ScheduledTask { [PSCustomObject]@{ TaskPath = '\'; TaskName = 'Nightly'; Principal = [PSCustomObject]@{ UserId = 'Administrador'; LogonType = $LogonType } } }
      Initialize-Policy
      $PolicyMeta.ManualActionReason | Should -Match "'Administrador' \(se usa en la tarea programada '\\Nightly'\)"
      Set-Policy
      $Script:Changed | Should -BeNullOrEmpty
    }

    It 'never changes the account used by the automatic logon of Windows' {
      Mock Get-PwdExpireAutoLogonUser { "$env:COMPUTERNAME\Administrador" }
      Initialize-Policy
      $PolicyMeta.ManualActionReason | Should -Match "'Administrador' \(se usa para el inicio de sesión automático"
      Set-Policy
      $Script:Changed | Should -BeNullOrEmpty
    }

    It 'never changes an account whose user cannot change the password' {
      ($Script:Accounts | Where-Object { $_.Name -eq 'Administrador' }) | Add-Member -NotePropertyName CannotChangePassword -NotePropertyValue $true
      Initialize-Policy
      $PolicyMeta.ManualActionReason | Should -Match "'Administrador' \(tiene activada la opción 'El usuario no puede cambiar la contraseña'"
      Set-Policy
      $Script:Changed | Should -BeNullOrEmpty
    }

    It 'only reports a manual action, without planning a change, when no account can be changed' {
      ($Script:Accounts | Where-Object { $_.Name -eq 'Administrador' }).NeverExpires = $false
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeFalse
      $PolicyMeta.ManualActionOnly | Should -BeTrue
    }

    It 'treats every account as a manual action when services cannot be checked' {
      Mock Get-CimInstance { throw 'RPC unavailable' } -ParameterFilter { $ClassName -eq 'Win32_Service' }
      Initialize-Policy
      Set-Policy
      $Script:Changed | Should -BeNullOrEmpty
      $PolicyMeta.RequiresManualAction | Should -BeTrue
    }

    It 'backs up the flag of each account by SID' {
      Initialize-Policy
      $Backup = @{}
      Backup-Policy
      $saved = $Backup['Pwd_ExpireEnabled']
      $saved.Format | Should -Be 2
      ($saved.Accounts | Where-Object { $_.Name -eq 'ana' }).Sid | Should -Be "$domain-1001"
      ($saved.Accounts | Where-Object { $_.Name -eq 'ana' }).NeverExpires | Should -BeTrue
    }

    It 'only backs up the enabled accounts whose password never expires when applying the profile, including those that need a manual action' {
      Initialize-Policy
      $Backup = @{}
      Backup-Policy
      $names = @($Backup['Pwd_ExpireEnabled'].Accounts.Name)
      $names | Should -Contain 'Administrador'
      $names | Should -Contain 'svc_backup'
      $names | Should -Contain 'ana'
      $names | Should -Not -Contain 'off'
      $names | Should -Not -Contain 'ok'
      $names | Should -Not -Contain 'Invitado'
      $names | Should -Not -Contain 'DefaultAccount'
      $names | Should -Not -Contain 'WDAGUtilityAccount'
    }

    It 'only backs up, before a restore, the current flag of the accounts listed in the backup being restored' {
      # Backup being restored, given by Invoke-CustomPolicy ($Backup is the copy taken before the restore)
      $SourceBackup = [ordered]@{ Pwd_ExpireEnabled = @{ Format = 2; Accounts = @(
            @{ Sid = "$domain-1005"; Name = 'old-name'; NeverExpires = $true }
            @{ Sid = "$domain-501"; Name = 'Invitado'; NeverExpires = $true }
            @{ Sid = "$domain-2000"; Name = 'gone'; NeverExpires = $true }
          ) } }
      $script:Info.Action = 'Restore'
      $Backup = @{}
      Backup-Policy
      $saved = @($Backup['Pwd_ExpireEnabled'].Accounts)
      $saved.Count | Should -Be 1
      $saved[0].Sid | Should -Be "$domain-1005"
      $saved[0].Name | Should -Be 'ok'
      $saved[0].NeverExpires | Should -BeFalse
    }

    It 'matches the accounts of a backup in the previous format by name before a restore' {
      $SourceBackup = [ordered]@{ Pwd_ExpireEnabled = @('ANA', 'missing') }
      $script:Info.Action = 'Restore'
      $Backup = @{}
      Backup-Policy
      @($Backup['Pwd_ExpireEnabled'].Accounts.Name) | Should -Be @('ana')
    }

    It 'never restores the accounts managed by Windows' {
      $Backup = @{ Pwd_ExpireEnabled = @{ Format = 2; Accounts = @(@{ Sid = "$domain-501"; Name = 'Invitado'; NeverExpires = $false }) } }
      $script:Info.Action = 'Restore'
      Assert-Policy | Should -BeTrue
      Restore-Policy
      $Script:Changed | Should -BeNullOrEmpty
    }

    It 'does not make a password expire on restore when the account is now in use, and accepts that in the check' {
      # Copy taken before a restore: Administrador expired then, but now a service uses it
      $Backup = @{ Pwd_ExpireEnabled = @{ Format = 2; Accounts = @(@{ Sid = "$domain-500"; Name = 'Administrador'; NeverExpires = $false }) } }
      Mock Get-CimInstance { [PSCustomObject]@{ Name = 'AppSvc'; StartName = '.\Administrador' } } -ParameterFilter { $ClassName -eq 'Win32_Service' }
      Initialize-Policy
      $script:Info.Action = 'Restore'
      Restore-Policy
      $Script:Changed | Should -BeNullOrEmpty
      Should -Invoke Add-ManualAction -ParameterFilter { $Reason -match "'Administrador' \(se usa en el servicio 'AppSvc'\)" }
      Assert-Policy | Should -BeTrue
    }

    It 'makes a password expire on restore when it is safe' {
      $Backup = @{ Pwd_ExpireEnabled = @{ Format = 2; Accounts = @(@{ Sid = "$domain-500"; Name = 'Administrador'; NeverExpires = $false }) } }
      Initialize-Policy
      $script:Info.Action = 'Restore'
      Assert-Policy | Should -BeFalse
      Restore-Policy
      $Script:Changed | Should -Be @('Administrador=False')
      Assert-Policy | Should -BeTrue
    }

    It 'reports deleted accounts even when every other account already has its original value' {
      $Backup = @{ Pwd_ExpireEnabled = @{ Format = 2; Accounts = @(
            @{ Sid = "$domain-1005"; Name = 'ok'; NeverExpires = $false }
            @{ Sid = "$domain-2000"; Name = 'gone'; NeverExpires = $true }
          ) } }
      Initialize-Policy
      $script:Info.Action = 'Restore'
      Assert-Policy | Should -BeTrue
      Should -Invoke Add-ManualAction -Times 1 -ParameterFilter { $Reason -match "'gone'" }
    }

    It 'reports the accounts that no longer exist as a manual action' {
      $Backup = @{ Pwd_ExpireEnabled = @{ Format = 2; Accounts = @(@{ Sid = "$domain-2000"; Name = 'gone'; NeverExpires = $true }) } }
      $script:Info.Action = 'Restore'
      Restore-Policy
      Should -Invoke Add-ManualAction -Times 1 -ParameterFilter { $GroupName -eq 'OP_ACC_5' -and $Reason -match 'gone' }
    }

    It 'restores after a Set (the restore is not skipped as "already original")' {
      Initialize-Policy
      $Backup = @{}
      Backup-Policy
      $Backup = ConvertTo-HashtableRecursive ($Backup | ConvertTo-Json -Depth 5 | ConvertFrom-Json)
      Set-Policy
      $script:Info.Action = 'Restore'
      Assert-Policy | Should -BeFalse
      Restore-Policy
      $Script:Changed | Should -Contain 'Administrador=True'
      Assert-Policy | Should -BeTrue
    }

    It 'restores renamed accounts by SID' {
      $Backup = @{ Pwd_ExpireEnabled = @{ Format = 2; Accounts = @(@{ Sid = "$domain-1005"; Name = 'old-name'; NeverExpires = $true }) } }
      $script:Info.Action = 'Restore'
      Restore-Policy
      $Script:Changed | Should -Be @('ok=True')
    }

    It 'restores a backup in the previous format (list of names)' {
      $Backup = @{ Pwd_ExpireEnabled = @('ok', 'missing') }
      $script:Info.Action = 'Restore'
      Restore-Policy
      $Script:Changed | Should -Be @('ok=True')
      Should -Invoke Add-ManualAction -Times 1 -ParameterFilter { $Reason -match 'missing' }
    }

    It 'fails before a restore when the backup being restored is not available' {
      $SourceBackup = $null
      $script:Info.Action = 'Restore'
      $Backup = @{}
      { Backup-Policy } | Should -Throw
    }

    It 'never changes the accounts excluded in the configuration (<Case>)' -ForEach @(
      @{ Case = 'by name'; Identity = 'ADMINISTRADOR' }
      @{ Case = 'by SID'; Identity = 'S-1-5-21-1-2-3-500' }
      @{ Case = 'by computer and name'; Identity = '.\Administrador' }
    ) {
      $script:Config = [PSCustomObject]@{ PasswordNeverExpiresExclusions = @($Identity) }
      try {
        Initialize-Policy
        $PolicyMeta.ManualActionReason | Should -Match "'Administrador' \(excluida en la configuración \(PasswordNeverExpiresExclusions\)\)"
        $PolicyMeta.CurrentValue | Where-Object { $_ -like 'Administrador*' } | Should -Match 'requiere acción manual'
        Set-Policy
        $Script:Changed | Should -BeNullOrEmpty
        $PolicyMeta.ManualActionOnly | Should -BeTrue
      }
      finally {
        $script:Config = $null
      }
    }

    It 'reports the configured exclusion even when services cannot be checked' {
      $script:Config = [PSCustomObject]@{ PasswordNeverExpiresExclusions = @('Administrador') }
      Mock Get-CimInstance { throw 'RPC unavailable' } -ParameterFilter { $ClassName -eq 'Win32_Service' }
      try {
        Initialize-Policy
        $PolicyMeta.ManualActionReason | Should -Match "'Administrador' \(excluida en la configuración"
        $PolicyMeta.ManualActionReason | Should -Match "'ana' \(no se ha podido comprobar"
      }
      finally {
        $script:Config = $null
      }
    }

    It 'ignores exclusions that do not match any local account' {
      $script:Config = [PSCustomObject]@{ PasswordNeverExpiresExclusions = @('DOMINIO\otro', 'S-1-5-21-9-9-9-1000') }
      try {
        Initialize-Policy
        Set-Policy
        $Script:Changed | Should -Be @('Administrador=False')
      }
      finally {
        $script:Config = $null
      }
    }

    It 'rejects backup entries with an invalid SID' {
      $Backup = @{ Pwd_ExpireEnabled = @{ Format = 2; Accounts = @(@{ Sid = "S-1-5-21-1-2-3-1005`n"; Name = 'x'; NeverExpires = $true }) } }
      $script:Info.Action = 'Restore'
      { Restore-Policy } | Should -Throw
      $Script:Changed | Should -BeNullOrEmpty
    }
  }

  Describe 'Firewall (<ProfileName>)' -ForEach $FirewallFiles {
    BeforeAll {
      . $Path
      $PolicyInfo = [PSCustomObject]@{ Name = 'Firewall' }
      # Read by Backup-Policy (Save-Backup -GroupName); under StrictMode an unset variable throws
      $GroupName = 'OP_EXP_5'
      # Module functions the policies call; the real ones need an open log, run JSON and backup file
      Mock Show-TableRow { }
      Mock Show-Warning { }
      Mock Show-Info { }
      Mock Save-Backup { }
    }

    BeforeEach {
      $script:Info = [PSCustomObject]@{ Action = 'Set' }
      # Enabled state of each profile in the local store
      $Script:Profiles = @{ Domain = $true; Private = $false; Public = $true }
      # Other settings of the local store (by default, the values of the CCN template)
      $Script:FwSettings = @{}
      foreach ($k in @('Domain', 'Private', 'Public')) {
        $Script:FwSettings[$k] = @{ DefaultInboundAction = 'Block'; DefaultOutboundAction = 'Allow'; LogBlocked = 'True'; LogMaxSizeKilobytes = 4096 }
      }
      # Values that a group policy imposes on the effective state (ActiveStore) only
      $Script:ActiveOverride = @{}
      $Script:FwStores = New-Object System.Collections.Generic.List[string]
      $Script:Products = @()
      Mock Get-NetFirewallProfile {
        $store = "$($PesterBoundParameters['PolicyStore'])"
        $Script:FwStores.Add($store)
        foreach ($k in @($Script:Profiles.Keys)) {
          $p = [ordered]@{ Name = $k; Enabled = $Script:Profiles[$k] }
          foreach ($s in @($Script:FwSettings[$k].Keys)) { $p[$s] = $Script:FwSettings[$k][$s] }
          if ($store -eq 'ActiveStore' -and $Script:ActiveOverride.ContainsKey($k)) {
            foreach ($s in @($Script:ActiveOverride[$k].Keys)) { $p[$s] = $Script:ActiveOverride[$k][$s] }
          }
          [PSCustomObject]$p
        }
      }
      Mock Set-NetFirewallProfile {
        foreach ($p in @($PesterBoundParameters['Name'])) {
          if ($PesterBoundParameters.ContainsKey('Enabled')) { $Script:Profiles["$p"] = ("$($PesterBoundParameters['Enabled'])" -eq 'True') }
          foreach ($s in @('DefaultInboundAction', 'DefaultOutboundAction', 'LogBlocked', 'LogMaxSizeKilobytes')) {
            if ($PesterBoundParameters.ContainsKey($s)) { $Script:FwSettings["$p"][$s] = $PesterBoundParameters[$s] }
          }
        }
      }
      Mock Get-CimInstance { $Script:Products } -ParameterFilter { $ClassName -eq 'FirewallProduct' }
      $Script:RdpRules = @()
      Mock Get-NetFirewallRule { $Script:RdpRules }
      # Values of HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall, by profile
      $Script:FwGroupPolicy = @{}
      Mock Get-FirewallGroupPolicyValue { $Script:FwGroupPolicy }
    }

    It 'is marked as a Remote Desktop risk when enabling it would block Remote Desktop' {
      Initialize-Policy
      $PolicyMeta.AccessRisk | Should -Be 'RemoteDesktop'
    }

    It 'is not a Remote Desktop risk when a rule allows Remote Desktop or nothing changes' {
      $Script:RdpRules = @([PSCustomObject]@{ Direction = 'Inbound'; Enabled = 'True'; Action = 'Allow' })
      Initialize-Policy
      $PolicyMeta.AccessRisk | Should -BeNullOrEmpty
      $Script:RdpRules = @()
      $Script:Profiles.Private = $true
      Initialize-Policy
      $PolicyMeta.AccessRisk | Should -BeNullOrEmpty
    }

    It 'is a Remote Desktop risk when the Remote Desktop rules do not cover every profile that will be enabled (<Case>)' -ForEach @(
      @{ Case = 'only the shadowing rule'; Rules = @(@{ Name = 'RemoteDesktop-Shadow-In-TCP'; Profile = 0 }) }
      @{ Case = 'rule limited to the Domain profile'; Rules = @(@{ Name = 'RemoteDesktop-UserMode-In-TCP'; Profile = 1 }) }
    ) {
      $Script:RdpRules = @($Rules | ForEach-Object { [PSCustomObject]@{ Name = $_.Name; Direction = 'Inbound'; Enabled = 'True'; Action = 'Allow'; Profile = $_.Profile } })
      Initialize-Policy
      $PolicyMeta.AccessRisk | Should -Be 'RemoteDesktop'
    }

    It 'is not a Remote Desktop risk when the rule covers the profiles that will be enabled' {
      # Private is the only profile that is off
      $Script:RdpRules = @([PSCustomObject]@{ Name = 'RemoteDesktop-UserMode-In-TCP'; Direction = 'Inbound'; Enabled = 'True'; Action = 'Allow'; Profile = 2 })
      Initialize-Policy
      $PolicyMeta.AccessRisk | Should -BeNullOrEmpty
    }

    It 'is a Remote Desktop risk when Windows Firewall is off, even if a third-party firewall makes the policy comply' {
      $Script:Products = @([PSCustomObject]@{ displayName = 'Other FW'; productState = 0x41000 })
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeTrue
      $PolicyMeta.AccessRisk | Should -Be 'RemoteDesktop'
    }

    It 'restores Windows Firewall from a copy taken before a restore, even with a third-party firewall' {
      $Script:Products = @([PSCustomObject]@{ displayName = 'Other FW'; productState = 0x41000 })
      $Script:Profiles = @{ Domain = $false; Private = $false; Public = $false }
      $script:Info.Action = 'Restore'
      Initialize-Policy
      $Backup = @{}
      Backup-Policy
      $Backup = ConvertTo-HashtableRecursive ($Backup | ConvertTo-Json -Depth 5 | ConvertFrom-Json)
      $Backup.Firewall.SkipRestore | Should -BeFalse
      $Script:Profiles = @{ Domain = $true; Private = $true; Public = $true }
      Assert-Policy | Should -BeFalse
      Restore-Policy
      $Script:Profiles.Domain | Should -BeFalse
    }

    It 'records that a copy taken when applying the profile with an enabled third-party firewall must not be restored' {
      $Script:Products = @([PSCustomObject]@{ displayName = 'Other FW'; productState = 0x41000 })
      Initialize-Policy
      $Backup = @{}
      Backup-Policy
      $Backup.Firewall.SkipRestore | Should -BeTrue
    }

    It 'is not valid with a profile disabled' {
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeFalse
    }

    It 'is valid with an enabled third-party firewall' {
      $Script:Products = @([PSCustomObject]@{ displayName = 'Other FW'; productState = 0x41000 })
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeTrue
    }

    It 'does not count a registered but disabled third-party firewall' {
      $Script:Products = @([PSCustomObject]@{ displayName = 'Other FW'; productState = 0x40000 })
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeFalse
    }

    It 'validates the result of Set instead of always succeeding' {
      Initialize-Policy
      Mock Set-NetFirewallProfile { }
      Set-Policy
      Assert-Policy | Should -BeFalse
    }

    It 'restores the original state of each profile and checks it' {
      Initialize-Policy
      $Backup = @{}
      Backup-Policy
      $Backup = ConvertTo-HashtableRecursive ($Backup | ConvertTo-Json -Depth 5 | ConvertFrom-Json)
      Set-Policy
      $Script:Profiles.Private | Should -BeTrue
      $script:Info.Action = 'Restore'
      Assert-Policy | Should -BeFalse
      Restore-Policy
      $Script:Profiles.Private | Should -BeFalse
      Assert-Policy | Should -BeTrue
    }

    It 'does not restore Windows Firewall when the backup was taken with an enabled third-party firewall (<Case>)' -ForEach @(
      @{ Case = 'current format'; OtherFw = @(@{ Name = 'Other FW'; ProductState = 266240; Enabled = $true }) }
      @{ Case = 'previous format'; OtherFw = @(@{ Name = 'Other FW'; ProductState = 266240 }) }
    ) {
      $Backup = ConvertTo-HashtableRecursive (@{ Firewall = @{ Windows = @{ Domain = $false; Private = $false; Public = $false }; OtherFw = $OtherFw } } | ConvertTo-Json -Depth 5 | ConvertFrom-Json)
      $script:Info.Action = 'Restore'
      Assert-Policy | Should -BeTrue
      Restore-Policy
      Should -Invoke Set-NetFirewallProfile -Times 0
    }

    It 'restores Windows Firewall when the third-party firewall of the backup was disabled' {
      $Backup = ConvertTo-HashtableRecursive (@{ Firewall = @{ Windows = @{ Domain = $true; Private = $false; Public = $true }; OtherFw = @(@{ Name = 'Other FW'; ProductState = 262144; Enabled = $false }) } } | ConvertTo-Json -Depth 5 | ConvertFrom-Json)
      $Script:Profiles.Private = $true
      $script:Info.Action = 'Restore'
      Assert-Policy | Should -BeFalse
      Restore-Policy
      $Script:Profiles.Private | Should -BeFalse
    }

    It 'checks the effective state (ActiveStore) and reads the local store (PersistentStore) for the backup' {
      Initialize-Policy
      $Script:FwStores | Should -Contain 'ActiveStore'
      $Script:FwStores | Should -Contain 'PersistentStore'
    }

    It 'is not valid when inbound connections are allowed by default, and is a Remote Desktop risk without a rule' {
      $Script:Profiles.Private = $true
      $Script:FwSettings.Public.DefaultInboundAction = 'Allow'
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeFalse
      $PolicyMeta.Issues.Public | Should -Contain 'DefaultInboundAction'
      $PolicyMeta.AccessRisk | Should -Be 'RemoteDesktop'
      $Script:RdpRules = @([PSCustomObject]@{ Name = 'RemoteDesktop-UserMode-In-TCP'; Direction = 'Inbound'; Enabled = 'True'; Action = 'Allow'; Profile = 4 })
      Initialize-Policy
      $PolicyMeta.AccessRisk | Should -BeNullOrEmpty
    }

    It 'counts a default inbound action that is not configured as Block' {
      $Script:Profiles.Private = $true
      foreach ($k in @('Domain', 'Private', 'Public')) { $Script:FwSettings[$k].DefaultInboundAction = 'NotConfigured' }
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeTrue
      $PolicyMeta.AccessRisk | Should -BeNullOrEmpty
    }

    It 'accepts outbound connections blocked by default (stricter than the template) and does not change them' {
      $Script:Profiles.Private = $true
      foreach ($k in @('Domain', 'Private', 'Public')) { $Script:FwSettings[$k].DefaultOutboundAction = 'Block' }
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeTrue
    }

    It 'requires logging dropped packets and a log of at least 4096 KB, and never reduces a larger log' {
      $Script:Profiles.Private = $true
      $Script:FwSettings.Domain.LogBlocked = 'False'
      $Script:FwSettings.Private.LogMaxSizeKilobytes = 2048
      $Script:FwSettings.Public.LogMaxSizeKilobytes = 16384
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeFalse
      $PolicyMeta.Issues.Domain | Should -Be @('LogBlocked')
      $PolicyMeta.Issues.Private | Should -Be @('LogMaxSizeKilobytes')
      Set-Policy
      Should -Invoke Set-NetFirewallProfile -Times 2 -Exactly
      "$($Script:FwSettings.Domain.LogBlocked)" | Should -Be 'True'
      [long]$Script:FwSettings.Private.LogMaxSizeKilobytes | Should -Be 4096
      [long]$Script:FwSettings.Public.LogMaxSizeKilobytes | Should -Be 16384
      Assert-Policy | Should -BeTrue
    }

    It 'enables Windows Firewall with the template values when a profile is off' {
      $Script:FwSettings.Private = @{ DefaultInboundAction = 'Allow'; DefaultOutboundAction = 'Allow'; LogBlocked = 'False'; LogMaxSizeKilobytes = 4096 }
      Initialize-Policy
      Set-Policy
      Should -Invoke Set-NetFirewallProfile -Times 1 -Exactly -ParameterFilter {
        "$Name" -eq 'Private' -and "$Enabled" -eq 'True' -and "$DefaultInboundAction" -eq 'Block' -and "$LogBlocked" -eq 'True' -and "$PolicyStore" -eq 'PersistentStore'
      }
      Assert-Policy | Should -BeTrue
    }

    It 'reports a setting that only differs in the effective state (enforced by a group policy) as a manual action' {
      $Script:Profiles.Private = $true
      $Script:ActiveOverride.Private = @{ Enabled = $false }
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeFalse
      $PolicyMeta.RequiresManualAction | Should -BeTrue
      $PolicyMeta.ManualActionOnly | Should -BeTrue
      $PolicyMeta.ManualActionReason | Should -Match 'directiva de grupo'
      $PolicyMeta.ManualActionReason | Should -Match 'Private'
    }

    It 'reports the values of the group policy key as a manual action and still fixes the rest' {
      $Script:FwGroupPolicy = @{ Private = @{ EnableFirewall = 0 } }
      $Script:FwSettings.Domain.LogBlocked = 'False'
      Initialize-Policy
      $PolicyMeta.RequiresManualAction | Should -BeTrue
      $PolicyMeta.ManualActionOnly | Should -BeFalse
      $PolicyMeta.GroupPolicyIssues | Should -Be @('Private: activado')
    }

    It 'treats a group policy that allows inbound connections as a manual action' {
      $Script:Profiles.Private = $true
      $Script:FwSettings.Public.DefaultInboundAction = 'Allow'
      $Script:FwGroupPolicy = @{ Public = @{ DefaultInboundAction = 0 } }
      Initialize-Policy
      $PolicyMeta.ManualActionOnly | Should -BeTrue
      $PolicyMeta.GroupPolicyIssues | Should -Be @('Public: bloquear conexiones entrantes')
    }

    It 'backs up and restores the default actions and the logging settings' {
      $Script:Profiles.Private = $true
      $Script:FwSettings.Domain.LogBlocked = 'False'
      $Script:FwSettings.Domain.DefaultInboundAction = 'Allow'
      $Script:FwSettings.Public.LogMaxSizeKilobytes = 1024
      Initialize-Policy
      $Backup = @{}
      Backup-Policy
      $Backup = ConvertTo-HashtableRecursive ($Backup | ConvertTo-Json -Depth 5 | ConvertFrom-Json)
      $Backup.Firewall.Settings.Domain.LogBlocked | Should -Be 'False'
      $Backup.Firewall.Settings.Domain.DefaultInboundAction | Should -Be 'Allow'
      Set-Policy
      "$($Script:FwSettings.Domain.DefaultInboundAction)" | Should -Be 'Block'
      $script:Info.Action = 'Restore'
      Assert-Policy | Should -BeFalse
      Restore-Policy
      "$($Script:FwSettings.Domain.LogBlocked)" | Should -Be 'False'
      "$($Script:FwSettings.Domain.DefaultInboundAction)" | Should -Be 'Allow'
      [long]$Script:FwSettings.Public.LogMaxSizeKilobytes | Should -Be 1024
      Assert-Policy | Should -BeTrue
    }

    It 'rejects a backup with an invalid firewall setting (<Case>)' -ForEach @(
      @{ Case = 'unknown action'; Settings = @{ DefaultInboundAction = 'Open' } }
      @{ Case = 'log size out of range'; Settings = @{ LogMaxSizeKilobytes = 999999 } }
      @{ Case = 'value that is not text'; Settings = @{ LogBlocked = $true } }
    ) {
      $Backup = @{ Firewall = @{ Windows = @{ Domain = $true; Private = $true; Public = $true }; Settings = @{ Domain = $Settings; Private = @{}; Public = @{} } } }
      $script:Info.Action = 'Restore'
      { Restore-Policy } | Should -Throw
      Should -Invoke Set-NetFirewallProfile -Times 0
    }

    It 'does not claim that the settings of Windows Firewall comply when a third-party firewall protects the computer' {
      $Script:Products = @([PSCustomObject]@{ displayName = 'Other FW'; productState = 0x41000 })
      Initialize-Policy
      Test-Policy
      Should -Invoke Show-TableRow -Times 1 -ParameterFilter { $CurrentValue -match 'no verificable' }
    }

    It 'rejects a backup with non-boolean values' {
      $Backup = @{ Firewall = @{ Windows = @{ Domain = 'False'; Private = $true; Public = $true } } }
      $script:Info.Action = 'Restore'
      { Restore-Policy } | Should -Throw
    }
  }

  Describe 'Antivirus (<ProfileName>)' -ForEach $AntivirusFiles {
    BeforeAll {
      . $Path
      $PolicyInfo = [PSCustomObject]@{ Name = 'Antivirus' }
      # Read by Backup-Policy (Save-Backup -GroupName); under StrictMode an unset variable throws
      $GroupName = 'OP_EXP_6'
      # Module functions the policies call; the real ones need an open log, run JSON and backup file
      Mock Show-TableRow { }
      Mock Show-Warning { }
      Mock Show-Info { }
      Mock Save-Backup { }
    }

    BeforeEach {
      $script:Info = [PSCustomObject]@{ Action = 'Set' }
      Mock Get-CimInstance { @() } -ParameterFilter { $ClassName -eq 'AntivirusProduct' }
      Mock Get-MpComputerStatus { [PSCustomObject]@{ AMServiceEnabled = $true; AntivirusEnabled = $true; AntispywareEnabled = $true; RealTimeProtectionEnabled = $false } }
      # Read for the diagnosis of the manual action
      Mock Get-Service { [PSCustomObject]@{ Name = 'WinDefend'; Status = 'Running' } } -ParameterFilter { $Name -eq 'WinDefend' }
      Mock Test-Path { $false } -ParameterFilter { "$LiteralPath" -like '*Windows Defender*' }
    }

    It 'requires a manual action when real-time protection is off, and changes nothing' {
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeFalse
      $PolicyMeta.RequiresManualAction | Should -BeTrue
      $PolicyMeta.ManualActionOnly | Should -BeTrue
      Set-Policy
      Assert-Policy | Should -BeFalse
    }

    It 'is not valid when the Defender status cannot be read' {
      Mock Get-MpComputerStatus { throw 'not available' }
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeFalse
    }

    It 'is valid with Defender fully enabled' {
      Mock Get-MpComputerStatus { [PSCustomObject]@{ AMServiceEnabled = $true; AntivirusEnabled = $true; AntispywareEnabled = $true; RealTimeProtectionEnabled = $true } }
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeTrue
      $PolicyMeta.RequiresManualAction | Should -BeFalse
      $PolicyMeta.ManualActionOnly | Should -BeFalse
    }

    It 'is not valid when the Defender signatures are out of date (<Case>)' -ForEach @(
      @{ Case = 'reported out of date'; OutOfDate = $true; Age = 1 }
      @{ Case = 'older than the maximum age'; OutOfDate = $false; Age = 10 }
    ) {
      Mock Get-MpComputerStatus { [PSCustomObject]@{ AMServiceEnabled = $true; AntivirusEnabled = $true; AntispywareEnabled = $true; RealTimeProtectionEnabled = $true; DefenderSignaturesOutOfDate = $OutOfDate; AntivirusSignatureAge = $Age; AMRunningMode = 'Normal'; IsTamperProtected = $true } }
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeFalse
      $PolicyMeta.ManualActionOnly | Should -BeTrue
      $PolicyMeta.ManualActionReason | Should -Match 'firmas'
    }

    It 'is not valid when Defender is in passive mode' {
      Mock Get-MpComputerStatus { [PSCustomObject]@{ AMServiceEnabled = $true; AntivirusEnabled = $true; AntispywareEnabled = $true; RealTimeProtectionEnabled = $true; DefenderSignaturesOutOfDate = $false; AntivirusSignatureAge = 0; AMRunningMode = 'Passive mode'; IsTamperProtected = $false } }
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeFalse
      $PolicyMeta.ManualActionReason | Should -Match 'Passive mode'
    }

    It 'is valid with recent signatures in normal mode, and shows the signature age and tamper protection' {
      Mock Get-MpComputerStatus { [PSCustomObject]@{ AMServiceEnabled = $true; AntivirusEnabled = $true; AntispywareEnabled = $true; RealTimeProtectionEnabled = $true; DefenderSignaturesOutOfDate = $false; AntivirusSignatureAge = 1; AMRunningMode = 'Normal'; IsTamperProtected = $true } }
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeTrue
      Test-Policy
      Should -Invoke Show-TableRow -Times 1 -ParameterFilter { $CurrentValue -match 'firmas de hace 1 días' -and $CurrentValue -match 'alteraciones=On' }
    }

    It 'evaluates a third-party antivirus from productState (<Case>)' -ForEach @(
      @{ Case = 'enabled, signatures up to date'; State = 397568; Valid = $true }
      @{ Case = 'enabled, signatures out of date'; State = 397584; Valid = $false }
      @{ Case = 'disabled'; State = 393472; Valid = $false }
    ) {
      Mock Get-CimInstance { [PSCustomObject]@{ displayName = 'Other AV'; productState = $State } } -ParameterFilter { $ClassName -eq 'AntivirusProduct' }
      Mock Get-MpComputerStatus { throw 'not available' }
      Initialize-Policy
      $PolicyMeta.IsValid | Should -Be $Valid
    }

    It 'explains in the manual action what keeps Defender off' {
      Mock Get-Service { [PSCustomObject]@{ Name = 'WinDefend'; Status = 'Stopped' } } -ParameterFilter { $Name -eq 'WinDefend' }
      Mock Test-Path { $true } -ParameterFilter { "$LiteralPath" -like '*Windows Defender*' }
      Mock Get-ItemProperty { [PSCustomObject]@{ DisableAntiSpyware = 1 } } -ParameterFilter { "$LiteralPath" -like '*Windows Defender*' }
      Initialize-Policy
      $PolicyMeta.ManualActionReason | Should -Match 'protección en tiempo real desactivada'
      $PolicyMeta.ManualActionReason | Should -Match "WinDefend está 'Stopped'"
      $PolicyMeta.ManualActionReason | Should -Match 'DisableAntiSpyware'
    }
  }

  Describe 'Update_Level (<ProfileName>)' -ForEach $UpdateFiles {
    BeforeAll {
      . $Path
      $PolicyInfo = [PSCustomObject]@{ Name = 'Update_Level' }
      # Read by Backup-Policy (Save-Backup -GroupName); under StrictMode an unset variable throws
      $GroupName = 'OP_EXP_5'
      # Module functions the policies call; the real ones need an open log, run JSON and backup file
      Mock Show-TableRow { }
      Mock Show-Warning { }
      Mock Show-Info { }
      Mock Save-Backup { }
    }

    BeforeEach {
      $script:Info = [PSCustomObject]@{ Action = 'Set' }
      Mock Start-Process { throw 'Update_Level must not start processes' }
      Mock New-Object { throw 'Update_Level must not use COM in this test' } -ParameterFilter { $ComObject }
    }

    It 'uses the newest update with an installation date, ignoring Defender definitions and MSRT' {
      Mock Get-HotFix {
        [PSCustomObject]@{ HotFixID = 'KB5000001'; Description = 'Security Update'; InstalledOn = (Get-Date).AddDays(-20) }
        [PSCustomObject]@{ HotFixID = 'KB2267602'; Description = 'Security Update'; InstalledOn = (Get-Date).AddDays(-1) }
        [PSCustomObject]@{ HotFixID = 'KB5000002'; Description = 'Security Update'; InstalledOn = $null }
      }
      Initialize-Policy
      $PolicyMeta.DaysSinceLastUpdate | Should -Be 20
      $PolicyMeta.IsValid | Should -BeTrue
    }

    It 'does not comply, and never installs anything, when the last update is too old' {
      Mock Get-HotFix { [PSCustomObject]@{ HotFixID = 'KB5000001'; Description = 'Security Update'; InstalledOn = (Get-Date).AddDays(-90) } }
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeFalse
      $PolicyMeta.RequiresManualAction | Should -BeTrue
      $PolicyMeta.ManualActionOnly | Should -BeTrue
      Set-Policy
      Should -Invoke Start-Process -Times 0
    }

    It 'does not comply when the date of the last update cannot be determined' {
      Mock Get-HotFix { @() }
      Mock Get-LastWindowsUpdateDate { $null }
      Initialize-Policy
      $PolicyMeta.IsValid | Should -BeFalse
    }

    It 'only counts security updates: a newer update of another kind does not reset the counter' {
      Mock Get-HotFix {
        [PSCustomObject]@{ HotFixID = 'KB5000010'; Description = 'Update'; InstalledOn = (Get-Date).AddDays(-2) }
        [PSCustomObject]@{ HotFixID = 'KB5000011'; Description = 'Security Update'; InstalledOn = (Get-Date).AddDays(-45) }
      }
      Initialize-Policy
      $PolicyMeta.DaysSinceLastUpdate | Should -Be 45
      $PolicyMeta.LastUpdateId | Should -Be 'KB5000011'
      $PolicyMeta.IsValid | Should -BeFalse
    }

    It 'has a default threshold of 30 days' {
      Mock Get-HotFix { [PSCustomObject]@{ HotFixID = 'KB5000001'; Description = 'Security Update'; InstalledOn = (Get-Date).AddDays(-31) } }
      Initialize-Policy
      $PolicyMeta.MaxDaysSinceLastUpdate | Should -Be 30
      $PolicyMeta.IsValid | Should -BeFalse
    }

    It 'uses the threshold of the configuration key UpdateMaxDays when it is a positive integer (<Value>)' -ForEach @(
      @{ Value = 60; Expected = 60; Valid = $true }
      @{ Value = 0; Expected = 30; Valid = $false }
      @{ Value = 'abc'; Expected = 30; Valid = $false }
    ) {
      Mock Get-HotFix { [PSCustomObject]@{ HotFixID = 'KB5000001'; Description = 'Security Update'; InstalledOn = (Get-Date).AddDays(-45) } }
      $script:Config = [PSCustomObject]@{ UpdateMaxDays = $Value }
      try {
        Initialize-Policy
        $PolicyMeta.MaxDaysSinceLastUpdate | Should -Be $Expected
        $PolicyMeta.IsValid | Should -Be $Valid
      }
      finally {
        $script:Config = $null
      }
    }

    It 'shows the update, its date and the build of Windows with its update revision' {
      $script:Info = [PSCustomObject]@{ Action = 'Set'; System = [PSCustomObject]@{ Version = [PSCustomObject]@{ Build = 26100; Revision = 4061 } } }
      Mock Get-HotFix { [PSCustomObject]@{ HotFixID = 'KB5000001'; Description = 'Security Update'; InstalledOn = (Get-Date).AddDays(-3) } }
      Initialize-Policy
      $PolicyMeta.OsBuild | Should -Be '26100.4061'
      Test-Policy
      Should -Invoke Show-TableRow -Times 1 -ParameterFilter { $CurrentValue -match 'KB5000001' -and $CurrentValue -match '26100\.4061' }
    }

    It 'falls back to the security updates of the Windows Update history, recognised by category' {
      Mock Get-HotFix { [PSCustomObject]@{ HotFixID = 'KB5000030'; Description = 'Update'; InstalledOn = (Get-Date).AddDays(-1) } }
      $searcher = [PSCustomObject]@{ Entries = @(
          [PSCustomObject]@{ Operation = 1; ResultCode = 2; Title = 'Controlador (KB111)'; Date = (Get-Date).AddDays(-1); Categories = @([PSCustomObject]@{ CategoryID = 'ebfc1fc5-71a4-4f7b-9aca-3b9a503104a0' }) }
          [PSCustomObject]@{ Operation = 1; ResultCode = 2; Title = 'Actualización acumulativa (KB5000020)'; Date = (Get-Date).AddDays(-10); Categories = @([PSCustomObject]@{ CategoryID = '0fa1201d-4330-4fa8-8ae9-b877473b6441' }) }
          [PSCustomObject]@{ Operation = 1; ResultCode = 4; Title = 'Actualización acumulativa (KB5000021)'; Date = (Get-Date).AddDays(-2); Categories = @([PSCustomObject]@{ CategoryID = '0fa1201d-4330-4fa8-8ae9-b877473b6441' }) }
        ) }
      $searcher | Add-Member -MemberType ScriptMethod -Name GetTotalHistoryCount -Value { 3 }
      $searcher | Add-Member -MemberType ScriptMethod -Name QueryHistory -Value { param($Start, $Count) $this.Entries }
      $Script:UpdateSession = [PSCustomObject]@{ Searcher = $searcher }
      $Script:UpdateSession | Add-Member -MemberType ScriptMethod -Name CreateUpdateSearcher -Value { $this.Searcher }
      Mock New-Object { $Script:UpdateSession } -ParameterFilter { $ComObject }
      Initialize-Policy
      $PolicyMeta.DaysSinceLastUpdate | Should -Be 10
      $PolicyMeta.LastUpdateId | Should -Be 'KB5000020'
      $PolicyMeta.IsValid | Should -BeTrue
    }
  }

  Describe 'LocalAccounts' {
    BeforeEach {
      $Script:LocalAccounts = @(
        [PSCustomObject]@{ Sid = 'S-1-5-21-9-8-7-500'; Name = 'Administrador'; Enabled = $true; NeverExpires = $false; PasswordAgeDays = 90 }
        [PSCustomObject]@{ Sid = 'S-1-5-21-9-8-7-501'; Name = 'Invitado'; Enabled = $true; NeverExpires = $false; PasswordAgeDays = 400 }
        [PSCustomObject]@{ Sid = 'S-1-5-21-9-8-7-1001'; Name = 'ana'; Enabled = $true; NeverExpires = $false; PasswordAgeDays = 30 }
        [PSCustomObject]@{ Sid = 'S-1-5-21-9-8-7-1002'; Name = 'svc'; Enabled = $true; NeverExpires = $false; PasswordAgeDays = 200 }
        [PSCustomObject]@{ Sid = 'S-1-5-21-9-8-7-1003'; Name = 'never'; Enabled = $true; NeverExpires = $true; PasswordAgeDays = 500 }
        [PSCustomObject]@{ Sid = 'S-1-5-21-9-8-7-1004'; Name = 'off'; Enabled = $false; NeverExpires = $false; PasswordAgeDays = 500 }
      )
      Mock Get-WinEnsLocalAccount { $Script:LocalAccounts }
      Mock Get-WinEnsCurrentUserSid { 'S-1-5-21-9-8-7-500' }
      Mock Get-CimInstance { [PSCustomObject]@{ Name = 'AppSvc'; StartName = '.\svc' } } -ParameterFilter { $ClassName -eq 'Win32_Service' }
      Mock Get-ScheduledTask { @() }
      Mock Get-WinEnsAutoLogonUser { $null }
      Mock Show-Warning { }
    }

    It 'returns the enabled accounts whose password would expire at once, marking the current user and the accounts in use' {
      $result = @(Get-PasswordAgeExpiryWarning -MaximumAgeDays 60)
      @($result.Name) | Should -Be @('Administrador', 'svc')
      ($result | Where-Object { $_.Name -eq 'Administrador' }).IsCurrentUser | Should -BeTrue
      ($result | Where-Object { $_.Name -eq 'svc' }).IsCurrentUser | Should -BeFalse
      ($result | Where-Object { $_.Name -eq 'svc' }).InUseReason | Should -Match 'AppSvc'
      ($result | Where-Object { $_.Name -eq 'Administrador' }).InUseReason | Should -BeNullOrEmpty
    }

    It 'returns nothing when passwords never expire' {
      @(Get-PasswordAgeExpiryWarning -MaximumAgeDays 0).Count | Should -Be 0
      Should -Invoke Get-WinEnsLocalAccount -Times 0
    }

    It 'shows a warning and returns nothing when the accounts cannot be read' {
      Mock Get-WinEnsLocalAccount { throw 'ADSI no disponible' }
      @(Get-PasswordAgeExpiryWarning -MaximumAgeDays 60).Count | Should -Be 0
      Should -Invoke Show-Warning -Times 1
    }

    It 'still returns the accounts when their use cannot be checked' {
      Mock Get-CimInstance { throw 'RPC unavailable' } -ParameterFilter { $ClassName -eq 'Win32_Service' }
      $result = @(Get-PasswordAgeExpiryWarning -MaximumAgeDays 60)
      $result.Count | Should -Be 2
      @($result | Where-Object { $_.InUseReason }).Count | Should -Be 0
    }

    It 'counts the enabled local accounts of the Administrators group and lists the other members apart' {
      Mock Get-WinEnsLocalAdministratorMember {
        [PSCustomObject]@{ Sid = 'S-1-5-21-9-8-7-500'; Name = 'Administrador'; Class = 'User' }
        [PSCustomObject]@{ Sid = 'S-1-5-21-9-8-7-1001'; Name = 'ana'; Class = 'User' }
        [PSCustomObject]@{ Sid = 'S-1-5-21-9-8-7-1004'; Name = 'off'; Class = 'User' }
        [PSCustomObject]@{ Sid = 'S-1-5-21-111-222-333-512'; Name = 'Admins. del dominio'; Class = 'Group' }
      }
      $status = Get-LocalAdministratorStatus
      $status.Error | Should -BeNullOrEmpty
      @($status.EnabledAdministrators) | Should -Be @('Administrador', 'ana')
      @($status.OtherMembers) | Should -Be @('Admins. del dominio')
    }

    It 'returns the error instead of throwing when the Administrators group cannot be read' {
      Mock Get-WinEnsLocalAdministratorMember { throw 'acceso denegado' }
      $status = Get-LocalAdministratorStatus
      $status.Error | Should -Match 'acceso denegado'
      @($status.EnabledAdministrators).Count | Should -Be 0
    }

    It 'resolves local identities by SID, name, .\name and COMPUTER\name, but not domain accounts' {
      Resolve-WinEnsLocalAccountSid -Identity 'S-1-5-21-9-8-7-1001' -Accounts $Script:LocalAccounts | Should -Be 'S-1-5-21-9-8-7-1001'
      Resolve-WinEnsLocalAccountSid -Identity 'ANA' -Accounts $Script:LocalAccounts | Should -Be 'S-1-5-21-9-8-7-1001'
      Resolve-WinEnsLocalAccountSid -Identity '.\ana' -Accounts $Script:LocalAccounts | Should -Be 'S-1-5-21-9-8-7-1001'
      Resolve-WinEnsLocalAccountSid -Identity "$env:COMPUTERNAME\ana" -Accounts $Script:LocalAccounts | Should -Be 'S-1-5-21-9-8-7-1001'
      Resolve-WinEnsLocalAccountSid -Identity 'DOMINIO\ana' -Accounts $Script:LocalAccounts | Should -BeNullOrEmpty
      Resolve-WinEnsLocalAccountSid -Identity 'ana@contoso.com' -Accounts $Script:LocalAccounts | Should -BeNullOrEmpty
    }
  }

  Describe 'Invoke-CustomPolicy' {
    BeforeAll {
      # Minimal custom policy: Set-Policy only changes something when $Script:DemoPolicy.Changes is true
      $Script:DefineDemoPolicy = {
        function Initialize-Policy { $PolicyMeta.IsValid = [bool]$Script:DemoPolicy.Applied }
        function Test-Policy { }
        function Backup-Policy { $Script:DemoPolicy.Source = $SourceBackup }
        function Set-Policy { if ($Script:DemoPolicy.Changes) { $Script:DemoPolicy.Applied = $true } }
        function Restore-Policy { }
        function Assert-Policy {
          if ($Script:DemoPolicy.AssertThrows) { throw 'no se puede leer' }
          if ($Script:DemoPolicy.ManualOnAssert) { $PolicyMeta.RequiresManualAction = $true; $PolicyMeta.ManualActionReason = 'motivo' }
          Initialize-Policy
          return [bool]$PolicyMeta.IsValid
        }
      }
    }

    BeforeEach {
      $script:Info = [PSCustomObject]@{ Action = 'Set' }
      $Script:DemoPolicy = @{ Applied = $false; Changes = $false; AssertThrows = $false; ManualOnAssert = $false; Source = $null }
      $demoInfo = [PSCustomObject]@{ Name = 'Demo' }
      $demoMeta = [PSCustomObject]@{ Name = 'Demo'; Description = 'Demo'; Type = 'Custom'; Initialized = $true; IsValid = $false; RequiresManualAction = $false; ManualActionReason = $null }
      Mock Show-Success { }
      Mock Show-Warning { }
      Mock Show-Info { }
      Mock Add-ManualAction { }
      Mock Save-GlobalInfo { }
    }

    It 'does not report success when Set-Policy changes nothing' {
      . $Script:DefineDemoPolicy
      Invoke-CustomPolicy -GroupName 'G' -PolicyInfo $demoInfo -PolicyMeta $demoMeta -Backup @{} -Action 'Set'
      Should -Invoke Show-Success -Times 0
      Should -Invoke Show-Warning -Times 1 -ParameterFilter { $Message -match 'No se ha podido confirmar el ajuste' }
    }

    It 'reports success once the policy has been read again and complies' {
      $Script:DemoPolicy.Changes = $true
      . $Script:DefineDemoPolicy
      Invoke-CustomPolicy -GroupName 'G' -PolicyInfo $demoInfo -PolicyMeta $demoMeta -Backup @{} -Action 'Set'
      Should -Invoke Show-Success -Times 1 -ParameterFilter { $Message -match 'ajustada correctamente' }
    }

    It 'reports a manual action found while checking the result instead of success' {
      $Script:DemoPolicy.ManualOnAssert = $true
      . $Script:DefineDemoPolicy
      Invoke-CustomPolicy -GroupName 'G' -PolicyInfo $demoInfo -PolicyMeta $demoMeta -Backup @{} -Action 'Set'
      Should -Invoke Show-Success -Times 0
      Should -Invoke Add-ManualAction -Times 1 -ParameterFilter { $Reason -eq 'motivo' }
    }

    It 'does not report success when the result cannot be checked' {
      $Script:DemoPolicy.Changes = $true
      $Script:DemoPolicy.AssertThrows = $true
      . $Script:DefineDemoPolicy
      Invoke-CustomPolicy -GroupName 'G' -PolicyInfo $demoInfo -PolicyMeta $demoMeta -Backup @{} -Action 'Set'
      Should -Invoke Show-Success -Times 0
    }

    It 'gives the custom functions the backup being restored as $SourceBackup (<Case>)' -ForEach @(
      @{ Case = 'given explicitly'; Explicit = $true }
      @{ Case = 'read from the metadata of the group'; Explicit = $false }
    ) {
      $script:Info.Action = 'Restore'
      $source = [ordered]@{ Demo = 'original' }
      . $Script:DefineDemoPolicy
      if ($Explicit) {
        Invoke-CustomPolicy -GroupName 'G' -PolicyInfo $demoInfo -PolicyMeta $demoMeta -Backup @{} -Action 'Backup' -SourceBackup $source
      }
      else {
        $script:GroupMetaStore['WinEnsTestGroup'] = [PSCustomObject]@{ Backup = $source }
        try {
          Invoke-CustomPolicy -GroupName 'WinEnsTestGroup' -PolicyInfo $demoInfo -PolicyMeta $demoMeta -Backup @{} -Action 'Backup'
        }
        finally {
          $script:GroupMetaStore.Remove('WinEnsTestGroup')
        }
      }
      $Script:DemoPolicy.Source.Demo | Should -Be 'original'
    }

    It 'uses the backup of the action as $SourceBackup when the group has no metadata' {
      . $Script:DefineDemoPolicy
      Invoke-CustomPolicy -GroupName 'NoSuchGroup' -PolicyInfo $demoInfo -PolicyMeta $demoMeta -Backup @{ Demo = 'same' } -Action 'Backup'
      $Script:DemoPolicy.Source.Demo | Should -Be 'same'
    }
  }
}
