###############################################################################
# LocalAccounts.ps1
# Local user accounts and members of the local Administrators group, read
# through ADSI (the same in Windows PowerShell and PowerShell 7). Used by the
# Custom policies of op.acc.5/op.acc.6 and by the warnings shown before a
# profile is applied (for example, passwords that would expire at once).
###############################################################################

# True for Guest (-501), DefaultAccount (-503) and WDAGUtilityAccount (-504): Windows manages them and they are never
# changed nor counted
function Test-WinEnsManagedAccountSid {
  param([Parameter()][AllowNull()][string]$Sid)
  return ("$Sid" -match '-(501|503|504)\z')
}

# Returns the local user accounts: Sid, Name, Enabled, NeverExpires, CannotChangePassword, PasswordAgeDays and
# MaxPasswordAgeDays ($null when passwords never expire). Throws if they cannot be read
function Get-WinEnsLocalAccount {
  $computer = [ADSI]"WinNT://$env:COMPUTERNAME,computer"
  $children = $computer.psbase.Children
  [void]$children.SchemaFilter.Add('User')
  foreach ($entry in $children) {
    $flags = [int]$entry.UserFlags.Value
    $maxAge = [long]$entry.MaxPasswordAge.Value
    [PSCustomObject]@{
      Sid                  = (New-Object System.Security.Principal.SecurityIdentifier ([byte[]]$entry.objectSid.Value), 0).Value
      Name                 = [string]$entry.Name.Value
      Enabled              = -not ($flags -band 0x2)
      NeverExpires         = [bool]($flags -band 0x10000)
      # "User cannot change password": once the password expires, the user cannot sign in until an administrator resets it
      CannotChangePassword = [bool]($flags -band 0x40)
      PasswordAgeDays      = [long][math]::Floor([long]$entry.PasswordAge.Value / 86400)
      MaxPasswordAgeDays   = if ($maxAge -le 0 -or $maxAge -ge 0xFFFFFFFFL) { $null } else { [long][math]::Floor($maxAge / 86400) }
    }
  }
}

# Returns the SID of the account that runs the tool, or $null if it cannot be read
function Get-WinEnsCurrentUserSid {
  try {
    return [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
  }
  catch {
    return $null
  }
}

# Returns the name of the account used by the automatic logon of Windows (its password is stored as a secret), or $null
function Get-WinEnsAutoLogonUser {
  $winlogon = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' -ErrorAction Stop
  # Values that do not exist are not properties of the object
  $autoAdminLogon = "$(Get-PropertyValue $winlogon 'AutoAdminLogon')"
  $userName = "$(Get-PropertyValue $winlogon 'DefaultUserName')"
  $domainName = "$(Get-PropertyValue $winlogon 'DefaultDomainName')"
  if ($autoAdminLogon -ne '1' -or -not $userName) { return $null }
  if ($domainName) { return "$domainName\$userName" }
  return $userName
}

# Returns the SID of the local account an identity refers to (a SID, 'name', '.\name' or 'COMPUTER\name'), or $null
function Resolve-WinEnsLocalAccountSid {
  param(
    [Parameter()]
    [AllowNull()]
    [string]$Identity,
    [Parameter(Mandatory = $true)]
    [AllowEmptyCollection()]
    [object[]]$Accounts
  )
  $id = "$Identity".Trim()
  if (-not $id) { return $null }
  $bySid = @($Accounts | Where-Object { $_.Sid -eq $id })
  if ($bySid.Count -gt 0) { return $bySid[0].Sid }
  $name = $null
  if ($id -match '^(.+?)\\(.+)$') {
    if ($Matches[1] -eq '.' -or $Matches[1] -ieq $env:COMPUTERNAME) { $name = $Matches[2] }
  }
  elseif ($id -notmatch '@') { $name = $id }
  if ($name) {
    $byName = @($Accounts | Where-Object { $_.Name -ieq $name })
    if ($byName.Count -gt 0) { return $byName[0].Sid }
  }
  return $null
}

# Returns SID -> reason for the local accounts used by services, by scheduled tasks with a stored password or by the
# automatic logon. If their password expires, the service, task or logon stops working. -AutoLogonUser gives the
# account of the automatic logon when the caller already knows it ($null: there is none). Throws if a source cannot
# be read
function Get-WinEnsAccountsInUse {
  param(
    [Parameter(Mandatory = $true)]
    [AllowEmptyCollection()]
    [object[]]$Accounts,
    [Parameter()]
    [AllowNull()]
    [AllowEmptyString()]
    [string]$AutoLogonUser
  )

  $inUse = @{}
  foreach ($service in @(Get-CimInstance -ClassName Win32_Service -ErrorAction Stop)) {
    $sid = Resolve-WinEnsLocalAccountSid -Identity $service.StartName -Accounts $Accounts
    if ($sid) { $inUse[$sid] = "se usa en el servicio '$($service.Name)'" }
  }
  foreach ($task in @(Get-ScheduledTask -ErrorAction Stop)) {
    # Tasks that store the password of the account ('Password' or 'InteractiveOrPassword') stop running when it expires
    if ("$($task.Principal.LogonType)" -notin @('Password', 'InteractiveOrPassword')) { continue }
    $sid = Resolve-WinEnsLocalAccountSid -Identity $task.Principal.UserId -Accounts $Accounts
    if ($sid) { $inUse[$sid] = "se usa en la tarea programada '$($task.TaskPath)$($task.TaskName)'" }
  }
  $autoLogon = if ($PSBoundParameters.ContainsKey('AutoLogonUser')) { $AutoLogonUser } else { Get-WinEnsAutoLogonUser }
  if ($autoLogon) {
    $sid = Resolve-WinEnsLocalAccountSid -Identity $autoLogon -Accounts $Accounts
    if ($sid) { $inUse[$sid] = "se usa para el inicio de sesión automático de Windows" }
  }
  return $inUse
}

# Returns the enabled local accounts whose password would expire at once if the maximum password age became
# -MaximumAgeDays: their password is at least that old and does not have the "password never expires" flag. Each
# entry has Sid, Name, PasswordAgeDays, IsCurrentUser (the account that runs the tool) and InUseReason (used by a
# service, a scheduled task or the automatic logon; $null otherwise). 0 or less means "passwords never expire": no
# account is returned. It never throws: if the accounts cannot be read, it shows a warning and returns nothing
function Get-PasswordAgeExpiryWarning {
  param(
    [Parameter(Mandatory = $true)]
    [long]$MaximumAgeDays
  )

  if ($MaximumAgeDays -le 0) { return }
  try {
    $all = @(Get-WinEnsLocalAccount)
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Show-Warning "No se ha podido comprobar qué contraseñas caducarían al cambiar su duración máxima: $_"
    return
  }

  $affected = @($all | Where-Object {
      $_.Enabled -and -not $_.NeverExpires -and -not (Test-WinEnsManagedAccountSid $_.Sid) -and $_.PasswordAgeDays -ge $MaximumAgeDays
    })
  if ($affected.Count -eq 0) { return }

  $currentSid = Get-WinEnsCurrentUserSid
  $inUse = @{}
  try {
    $inUse = Get-WinEnsAccountsInUse -Accounts $all
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Show-Warning "No se ha podido comprobar si esas cuentas se usan en servicios, tareas programadas o el inicio de sesión automático: $_" -NoConsole
  }

  foreach ($account in $affected) {
    [PSCustomObject]@{
      Sid             = $account.Sid
      Name            = $account.Name
      PasswordAgeDays = $account.PasswordAgeDays
      IsCurrentUser   = [bool]($currentSid -and $account.Sid -eq $currentSid)
      InUseReason     = $(if ($inUse.ContainsKey($account.Sid)) { $inUse[$account.Sid] } else { $null })
    }
  }
}

# Returns the members of the local Administrators group (S-1-5-32-544, whose name depends on the language of Windows):
# Sid, Name and Class ('User' or 'Group'). ADSI also lists members that Get-LocalGroupMember cannot resolve (orphaned
# SIDs, Microsoft Entra ID accounts). Throws if the group cannot be read
function Get-WinEnsLocalAdministratorMember {
  $groupSid = New-Object System.Security.Principal.SecurityIdentifier ('S-1-5-32-544')
  $groupName = ($groupSid.Translate([System.Security.Principal.NTAccount]).Value -split '\\')[-1]
  $group = [ADSI]"WinNT://$env:COMPUTERNAME/$groupName,group"
  foreach ($member in @($group.psbase.Invoke('Members'))) {
    $type = $member.GetType()
    $sidBytes = $type.InvokeMember('objectSid', 'GetProperty', $null, $member, $null)
    [PSCustomObject]@{
      Sid   = (New-Object System.Security.Principal.SecurityIdentifier ([byte[]]$sidBytes), 0).Value
      Name  = [string]$type.InvokeMember('Name', 'GetProperty', $null, $member, $null)
      Class = [string]$type.InvokeMember('Class', 'GetProperty', $null, $member, $null)
    }
  }
}

# Returns the enabled local user accounts that are members of the local Administrators group. Members that are not
# local accounts (domain or Microsoft Entra ID accounts, groups) cannot be evaluated here and are listed apart.
# Result: { EnabledAdministrators = names; OtherMembers = names; Error = message if the check failed }. Never throws
function Get-LocalAdministratorStatus {
  try {
    $accounts = @(Get-WinEnsLocalAccount)
    $members = @(Get-WinEnsLocalAdministratorMember)
    $enabled = New-Object System.Collections.Generic.List[string]
    $others = New-Object System.Collections.Generic.List[string]
    foreach ($member in $members) {
      $memberSid = "$($member.Sid)"
      $local = @($accounts | Where-Object { $_.Sid -eq $memberSid })
      if ($local.Count -eq 0) {
        $others.Add($(if ("$($member.Name)") { "$($member.Name)" } else { $memberSid }))
      }
      elseif ($local[0].Enabled) {
        $enabled.Add("$($local[0].Name)")
      }
    }
    return [PSCustomObject]@{ EnabledAdministrators = $enabled.ToArray(); OtherMembers = $others.ToArray(); Error = $null }
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    return [PSCustomObject]@{ EnabledAdministrators = @(); OtherMembers = @(); Error = "$_" }
  }
}
