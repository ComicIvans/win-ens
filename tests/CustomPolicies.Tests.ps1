###############################################################################
# CustomPolicies.Tests.ps1
# Pester 5+ tests for the Custom policies Pwd_ExpireEnabled, Firewall,
# Antivirus and Update_Level (shared catalog). System cmdlets
# are mocked: nothing is read from or changed on the computer.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery {
  # The shared catalog and the profiles' own files (ProfileName is 'Policies' for the catalog)
  $policyFolders = @((Join-Path $PSScriptRoot '..\Policies'), (Join-Path $PSScriptRoot '..\Profiles'))
  $find = { param($Name) Get-ChildItem -Path $policyFolders -Recurse -Filter "$Name.ps1" | ForEach-Object { @{ Path = $_.FullName; ProfileName = $_.Directory.Parent.Name } } }
  $pwdFiles = & $find 'Pwd_ExpireEnabled'
  $firewallFiles = & $find 'Firewall'
  $antivirusFiles = & $find 'Antivirus'
  $updateFiles = & $find 'Update_Level'
}

BeforeAll {
  . (Join-Path $PSScriptRoot '..\Modules\Utils.ps1')

  # Stubs for commands that may not exist in every edition (Pester can only mock existing commands)
  foreach ($name in @('Get-LocalUser', 'Get-ScheduledTask', 'Get-NetFirewallProfile', 'Set-NetFirewallProfile', 'Get-NetFirewallRule', 'Get-MpComputerStatus', 'Get-HotFix')) {
    if (-not (Get-Command -Name $name -ErrorAction SilentlyContinue)) {
      Set-Item -Path "Function:\global:$name" -Value { param([Parameter(ValueFromRemainingArguments = $true)]$Rest) }
    }
  }

  function Show-TableRow { param($PolicyName, $ExpectedValue, $CurrentValue, [switch]$ValidValue) }
  function Show-Warning { param($Message, [switch]$NoConsole) }
  function Show-Info { param($Message, [switch]$NoConsole) }
  function Save-Backup { }
}

Describe 'Pwd_ExpireEnabled (<ProfileName>)' -ForEach $pwdFiles {
  BeforeAll {
    . $Path
    $PolicyInfo = [PSCustomObject]@{ Name = 'Pwd_ExpireEnabled' }
    $GroupName = 'OP_ACC_5'
    $domain = 'S-1-5-21-1-2-3'
  }

  BeforeEach {
    $Global:Info = [PSCustomObject]@{ Action = 'Set' }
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
    $GroupMeta = [PSCustomObject]@{ Backup = [ordered]@{ Pwd_ExpireEnabled = @{ Format = 2; Accounts = @(
            @{ Sid = "$domain-1005"; Name = 'old-name'; NeverExpires = $true }
            @{ Sid = "$domain-501"; Name = 'Invitado'; NeverExpires = $true }
            @{ Sid = "$domain-2000"; Name = 'gone'; NeverExpires = $true }
          ) } } }
    $Global:Info.Action = 'Restore'
    $Backup = @{}
    Backup-Policy
    $saved = @($Backup['Pwd_ExpireEnabled'].Accounts)
    $saved.Count | Should -Be 1
    $saved[0].Sid | Should -Be "$domain-1005"
    $saved[0].Name | Should -Be 'ok'
    $saved[0].NeverExpires | Should -BeFalse
  }

  It 'matches the accounts of a backup in the previous format by name before a restore' {
    $GroupMeta = [PSCustomObject]@{ Backup = [ordered]@{ Pwd_ExpireEnabled = @('ANA', 'missing') } }
    $Global:Info.Action = 'Restore'
    $Backup = @{}
    Backup-Policy
    @($Backup['Pwd_ExpireEnabled'].Accounts.Name) | Should -Be @('ana')
  }

  It 'never restores the accounts managed by Windows' {
    $Backup = @{ Pwd_ExpireEnabled = @{ Format = 2; Accounts = @(@{ Sid = "$domain-501"; Name = 'Invitado'; NeverExpires = $false }) } }
    $Global:Info.Action = 'Restore'
    Assert-Policy | Should -BeTrue
    Restore-Policy
    $Script:Changed | Should -BeNullOrEmpty
  }

  It 'does not make a password expire on restore when the account is now in use, and accepts that in the check' {
    # Copy taken before a restore: Administrador expired then, but now a service uses it
    $Backup = @{ Pwd_ExpireEnabled = @{ Format = 2; Accounts = @(@{ Sid = "$domain-500"; Name = 'Administrador'; NeverExpires = $false }) } }
    Mock Get-CimInstance { [PSCustomObject]@{ Name = 'AppSvc'; StartName = '.\Administrador' } } -ParameterFilter { $ClassName -eq 'Win32_Service' }
    Initialize-Policy
    $Global:Info.Action = 'Restore'
    Restore-Policy
    $Script:Changed | Should -BeNullOrEmpty
    Should -Invoke Add-ManualAction -ParameterFilter { $Reason -match "'Administrador' \(se usa en el servicio 'AppSvc'\)" }
    Assert-Policy | Should -BeTrue
  }

  It 'makes a password expire on restore when it is safe' {
    $Backup = @{ Pwd_ExpireEnabled = @{ Format = 2; Accounts = @(@{ Sid = "$domain-500"; Name = 'Administrador'; NeverExpires = $false }) } }
    Initialize-Policy
    $Global:Info.Action = 'Restore'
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
    $Global:Info.Action = 'Restore'
    Assert-Policy | Should -BeTrue
    Should -Invoke Add-ManualAction -Times 1 -ParameterFilter { $Reason -match "'gone'" }
  }

  It 'reports the accounts that no longer exist as a manual action' {
    $Backup = @{ Pwd_ExpireEnabled = @{ Format = 2; Accounts = @(@{ Sid = "$domain-2000"; Name = 'gone'; NeverExpires = $true }) } }
    $Global:Info.Action = 'Restore'
    Restore-Policy
    Should -Invoke Add-ManualAction -Times 1 -ParameterFilter { $GroupName -eq 'OP_ACC_5' -and $Reason -match 'gone' }
  }

  It 'restores after a Set (the restore is not skipped as "already original")' {
    Initialize-Policy
    $Backup = @{}
    Backup-Policy
    $Backup = ConvertTo-HashtableRecursive ($Backup | ConvertTo-Json -Depth 5 | ConvertFrom-Json)
    Set-Policy
    $Global:Info.Action = 'Restore'
    Assert-Policy | Should -BeFalse
    Restore-Policy
    $Script:Changed | Should -Contain 'Administrador=True'
    Assert-Policy | Should -BeTrue
  }

  It 'restores renamed accounts by SID' {
    $Backup = @{ Pwd_ExpireEnabled = @{ Format = 2; Accounts = @(@{ Sid = "$domain-1005"; Name = 'old-name'; NeverExpires = $true }) } }
    $Global:Info.Action = 'Restore'
    Restore-Policy
    $Script:Changed | Should -Be @('ok=True')
  }

  It 'restores a backup in the previous format (list of names)' {
    $Backup = @{ Pwd_ExpireEnabled = @('ok', 'missing') }
    $Global:Info.Action = 'Restore'
    Restore-Policy
    $Script:Changed | Should -Be @('ok=True')
    Should -Invoke Add-ManualAction -Times 1 -ParameterFilter { $Reason -match 'missing' }
  }

  It 'rejects backup entries with an invalid SID' {
    $Backup = @{ Pwd_ExpireEnabled = @{ Format = 2; Accounts = @(@{ Sid = "S-1-5-21-1-2-3-1005`n"; Name = 'x'; NeverExpires = $true }) } }
    $Global:Info.Action = 'Restore'
    { Restore-Policy } | Should -Throw
    $Script:Changed | Should -BeNullOrEmpty
  }
}

Describe 'Firewall (<ProfileName>)' -ForEach $firewallFiles {
  BeforeAll {
    . $Path
    $PolicyInfo = [PSCustomObject]@{ Name = 'Firewall' }
  }

  BeforeEach {
    $Global:Info = [PSCustomObject]@{ Action = 'Set' }
    $Script:Profiles = @{ Domain = $true; Private = $false; Public = $true }
    $Script:Products = @()
    Mock Get-NetFirewallProfile { foreach ($k in $Script:Profiles.Keys) { [PSCustomObject]@{ Name = $k; Enabled = $Script:Profiles[$k] } } }
    Mock Set-NetFirewallProfile { foreach ($p in $Name) { $Script:Profiles["$p"] = ("$Enabled" -eq 'True') } }
    Mock Get-CimInstance { $Script:Products } -ParameterFilter { $ClassName -eq 'FirewallProduct' }
    $Script:RdpRules = @()
    Mock Get-NetFirewallRule { $Script:RdpRules }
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
    $Global:Info.Action = 'Restore'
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
    $Global:Info.Action = 'Restore'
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
    $Global:Info.Action = 'Restore'
    Assert-Policy | Should -BeTrue
    Restore-Policy
    Should -Invoke Set-NetFirewallProfile -Times 0
  }

  It 'restores Windows Firewall when the third-party firewall of the backup was disabled' {
    $Backup = ConvertTo-HashtableRecursive (@{ Firewall = @{ Windows = @{ Domain = $true; Private = $false; Public = $true }; OtherFw = @(@{ Name = 'Other FW'; ProductState = 262144; Enabled = $false }) } } | ConvertTo-Json -Depth 5 | ConvertFrom-Json)
    $Script:Profiles.Private = $true
    $Global:Info.Action = 'Restore'
    Assert-Policy | Should -BeFalse
    Restore-Policy
    $Script:Profiles.Private | Should -BeFalse
  }

  It 'rejects a backup with non-boolean values' {
    $Backup = @{ Firewall = @{ Windows = @{ Domain = 'False'; Private = $true; Public = $true } } }
    $Global:Info.Action = 'Restore'
    { Restore-Policy } | Should -Throw
  }
}

Describe 'Antivirus (<ProfileName>)' -ForEach $antivirusFiles {
  BeforeAll {
    . $Path
    $PolicyInfo = [PSCustomObject]@{ Name = 'Antivirus' }
  }

  BeforeEach {
    $Global:Info = [PSCustomObject]@{ Action = 'Set' }
    Mock Get-CimInstance { @() } -ParameterFilter { $ClassName -eq 'AntivirusProduct' }
    Mock Get-MpComputerStatus { [PSCustomObject]@{ AMServiceEnabled = $true; AntivirusEnabled = $true; AntispywareEnabled = $true; RealTimeProtectionEnabled = $false } }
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
}

Describe 'Update_Level (<ProfileName>)' -ForEach $updateFiles {
  BeforeAll {
    . $Path
    $PolicyInfo = [PSCustomObject]@{ Name = 'Update_Level' }
  }

  BeforeEach {
    $Global:Info = [PSCustomObject]@{ Action = 'Set' }
    Mock Start-Process { throw 'Update_Level must not start processes' }
    Mock New-Object { throw 'Update_Level must not use COM in this test' } -ParameterFilter { $ComObject }
  }

  It 'uses the newest update with an installation date, ignoring Defender definitions and MSRT' {
    Mock Get-HotFix {
      [PSCustomObject]@{ HotFixID = 'KB5000001'; InstalledOn = (Get-Date).AddDays(-20) }
      [PSCustomObject]@{ HotFixID = 'KB2267602'; InstalledOn = (Get-Date).AddDays(-1) }
      [PSCustomObject]@{ HotFixID = 'KB5000002'; InstalledOn = $null }
    }
    Initialize-Policy
    $PolicyMeta.DaysSinceLastUpdate | Should -Be 20
    $PolicyMeta.IsValid | Should -BeTrue
  }

  It 'does not comply, and never installs anything, when the last update is too old' {
    Mock Get-HotFix { [PSCustomObject]@{ HotFixID = 'KB5000001'; InstalledOn = (Get-Date).AddDays(-90) } }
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
}
