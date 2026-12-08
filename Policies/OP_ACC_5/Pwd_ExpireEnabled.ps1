###############################################################################
# Pwd_ExpireEnabled.ps1
# Cuentas cuyas contraseñas nunca expiran
###############################################################################

[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name                 = 'Pwd_ExpireEnabled'
  Description          = 'Cuentas cuyas contraseñas nunca expiran'
  Type                 = 'Custom'
  EnsMeasure           = 'op.acc.6'
  IsValid              = $null
  CurrentValue         = $null
  Accounts             = $null
  RequiresManualAction = $false
  ManualActionOnly     = $false
  ManualActionReason   = $null
  RestoreMissing       = @()   # Names of the backup accounts that no longer exist
  RestoreBlocked       = @{}   # SID -> reason, for the accounts whose restore was skipped to avoid a lockout
}

# True for Guest (-501), DefaultAccount (-503) and WDAGUtilityAccount (-504): Windows manages them and they are never changed
function Test-PwdExpireExcludedSid {
  param([Parameter()][AllowNull()][string]$Sid)
  return ("$Sid" -match '-(501|503|504)\z')
}

# Returns the local user accounts (read through ADSI, which works the same in Windows PowerShell and PowerShell 7)
function Get-PwdExpireLocalAccount {
  $computer = [ADSI]"WinNT://$env:COMPUTERNAME,computer"
  $children = $computer.psbase.Children
  [void]$children.SchemaFilter.Add('User')
  foreach ($entry in $children) {
    $flags = [int]$entry.UserFlags.Value
    $maxAge = [long]$entry.MaxPasswordAge.Value
    [PSCustomObject]@{
      Sid                = (New-Object System.Security.Principal.SecurityIdentifier ([byte[]]$entry.objectSid.Value), 0).Value
      Name               = [string]$entry.Name.Value
      Enabled            = -not ($flags -band 0x2)
      NeverExpires       = [bool]($flags -band 0x10000)
      # "User cannot change password": once the password expires, the user cannot sign in until an administrator resets it
      CannotChangePassword = [bool]($flags -band 0x40)
      PasswordAgeDays    = [long][math]::Floor([long]$entry.PasswordAge.Value / 86400)
      MaxPasswordAgeDays = if ($maxAge -le 0 -or $maxAge -ge 0xFFFFFFFFL) { $null } else { [long][math]::Floor($maxAge / 86400) }
    }
  }
}

# Sets or clears the "password never expires" flag of a local account (the name comes from Get-PwdExpireLocalAccount)
function Set-PwdExpireNeverExpires {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Name,
    [Parameter(Mandatory = $true)]
    [bool]$NeverExpires
  )
  $user = [ADSI]"WinNT://$env:COMPUTERNAME/$Name,user"
  $flags = [int]$user.UserFlags.Value
  $newFlags = if ($NeverExpires) { $flags -bor 0x10000 } else { $flags -band (-bnot 0x10000) }
  if ($newFlags -ne $flags) {
    $user.UserFlags.Value = $newFlags
    $user.SetInfo()
  }
}

# Returns the name of the account used by the automatic logon of Windows (its password is stored as a secret), or $null
function Get-PwdExpireAutoLogonUser {
  $winlogon = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' -ErrorAction Stop
  if ("$($winlogon.AutoAdminLogon)" -ne '1' -or -not "$($winlogon.DefaultUserName)") { return $null }
  if ("$($winlogon.DefaultDomainName)") { return "$($winlogon.DefaultDomainName)\$($winlogon.DefaultUserName)" }
  return "$($winlogon.DefaultUserName)"
}

# Returns the SIDs of the accounts used by services, by scheduled tasks with a stored password or by the automatic logon.
# If their password expires, the service, task or logon stops working, so they are never changed automatically
function Get-PwdExpireAccountsInUse {
  # $Accounts is used by the $resolve script block
  [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', 'Accounts')]
  param(
    [Parameter(Mandatory = $true)]
    [AllowEmptyCollection()]
    [object[]]$Accounts
  )

  $resolve = {
    param([string]$Identity)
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

  $inUse = @{}
  foreach ($service in @(Get-CimInstance -ClassName Win32_Service -ErrorAction Stop)) {
    $sid = & $resolve $service.StartName
    if ($sid) { $inUse[$sid] = "se usa en el servicio '$($service.Name)'" }
  }
  foreach ($task in @(Get-ScheduledTask -ErrorAction Stop)) {
    # Tasks that store the password of the account ('Password' or 'InteractiveOrPassword') stop running when it expires
    if ("$($task.Principal.LogonType)" -notin @('Password', 'InteractiveOrPassword')) { continue }
    $sid = & $resolve $task.Principal.UserId
    if ($sid) { $inUse[$sid] = "se usa en la tarea programada '$($task.TaskPath)$($task.TaskName)'" }
  }
  $autoLogon = Get-PwdExpireAutoLogonUser
  if ($autoLogon) {
    $sid = & $resolve $autoLogon
    if ($sid) { $inUse[$sid] = "se usa para el inicio de sesión automático de Windows" }
  }
  return $inUse
}

# Checks how the accounts are used. Returns { InUse = SID -> reason; Error = message if the check failed }
function Get-PwdExpireUsage {
  param(
    [Parameter(Mandatory = $true)]
    [AllowEmptyCollection()]
    [object[]]$Accounts
  )
  try {
    $inUse = Get-PwdExpireAccountsInUse -Accounts $Accounts
    # Accounts linked to a Microsoft or Entra ID account sign in with the password of that account:
    # making the local password expire could leave the user unable to sign in
    foreach ($user in @(Get-LocalUser -ErrorAction Stop)) {
      if ("$($user.PrincipalSource)" -in @('MicrosoftAccount', 'AzureAD')) {
        $inUse["$($user.SID)"] = "cuenta vinculada a una cuenta Microsoft o Entra ID"
      }
    }
    return [PSCustomObject]@{ InUse = $inUse; Error = $null }
  }
  catch {
    return [PSCustomObject]@{ InUse = @{}; Error = "$_" }
  }
}

# Returns why making the password of an account expire could lock it out, or $null if it is safe
function Get-PwdExpireBlockReason {
  param(
    [Parameter(Mandatory = $true)]
    [object]$Account,
    [Parameter(Mandatory = $true)]
    [object]$Usage
  )
  if ($Usage.Error) { return "no se ha podido comprobar si se usa en servicios, tareas programadas o una cuenta Microsoft ($($Usage.Error))" }
  if ($Usage.InUse.ContainsKey($Account.Sid)) { return $Usage.InUse[$Account.Sid] }
  if ($Account.CannotChangePassword) {
    return "tiene activada la opción 'El usuario no puede cambiar la contraseña': si caduca, no podrá iniciar sesión; quita esa opción primero"
  }
  if (Test-PwdExpireImmediately $Account) {
    # Clearing the flag would expire the password at once: it must be changed first
    return "la contraseña tiene $($Account.PasswordAgeDays) días y la duración máxima es de $($Account.MaxPasswordAgeDays), por lo que caducaría de inmediato; cámbiala primero"
  }
  return $null
}

# Converts a backup value into a list of { Sid, Name, NeverExpires } entries. Accepts the current format
# (Format = 2, accounts by SID) and the legacy one (a list with the names of the accounts that never expired)
function ConvertFrom-PwdExpireBackup {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )

  $entries = New-Object System.Collections.Generic.List[object]
  if ($null -eq $Value) { return , $entries.ToArray() }

  if ($Value -is [System.Collections.IDictionary] -or $Value -is [PSCustomObject]) {
    if ("$($Value.Format)" -ne '2') { throw "Formato de copia de respaldo no reconocido." }
    foreach ($account in @($Value.Accounts | Where-Object { $null -ne $_ })) {
      if ("$($account.Sid)" -notmatch '\AS-1-5-21-\d+-\d+-\d+-\d+\z' -or $account.NeverExpires -isnot [bool]) {
        throw "La copia de respaldo contiene una entrada no válida."
      }
      $entries.Add([PSCustomObject]@{ Sid = "$($account.Sid)"; Name = "$($account.Name)"; NeverExpires = $account.NeverExpires })
    }
    return , $entries.ToArray()
  }

  # Legacy format: names of the accounts whose password never expired
  foreach ($name in @($Value)) {
    if ($name -isnot [string] -or -not $name) { throw "La copia de respaldo contiene una entrada no válida." }
    $entries.Add([PSCustomObject]@{ Sid = $null; Name = $name; NeverExpires = $true })
  }
  return , $entries.ToArray()
}

# True if the password is older than the maximum password age: once the flag is cleared,
# the user will have to change it at the next logon
function Test-PwdExpireImmediately {
  param([Parameter(Mandatory = $true)][object]$Account)
  return ($null -ne $Account.MaxPasswordAgeDays -and $Account.PasswordAgeDays -ge $Account.MaxPasswordAgeDays)
}

function Initialize-Policy {
  $all = @(Get-PwdExpireLocalAccount)
  $regular = @($all | Where-Object { $_.Enabled -and -not (Test-PwdExpireExcludedSid $_.Sid) })
  $offending = @($regular | Where-Object { $_.NeverExpires })
  $PolicyMeta.RestoreMissing = @()
  $PolicyMeta.RestoreBlocked = @{}

  $usage = if ($offending.Count -gt 0) { Get-PwdExpireUsage -Accounts $all } else { [PSCustomObject]@{ InUse = @{}; Error = $null } }

  $PolicyMeta.Accounts = @(
    foreach ($account in $regular) {
      $reason = if ($account.NeverExpires) { Get-PwdExpireBlockReason -Account $account -Usage $usage } else { $null }
      $account | Add-Member -NotePropertyName InUseReason -NotePropertyValue $reason -Force -PassThru
    }
  )

  $blocked = @($PolicyMeta.Accounts | Where-Object { $_.NeverExpires -and $_.InUseReason })
  $changeable = @($PolicyMeta.Accounts | Where-Object { $_.NeverExpires -and -not $_.InUseReason })
  $PolicyMeta.CurrentValue = @(
    foreach ($account in @($PolicyMeta.Accounts | Where-Object { $_.NeverExpires })) {
      if ($account.InUseReason) { "$($account.Name) (requiere acción manual)" } else { $account.Name }
    }
  )
  if ($PolicyMeta.CurrentValue.Count -eq 0) { $PolicyMeta.CurrentValue = $null }
  $PolicyMeta.IsValid = ($offending.Count -eq 0)

  $PolicyMeta.RequiresManualAction = ($blocked.Count -gt 0)
  # Nothing can be changed automatically: the policy is only reported as a manual action
  $PolicyMeta.ManualActionOnly = ($blocked.Count -gt 0 -and $changeable.Count -eq 0)
  $PolicyMeta.ManualActionReason = if ($blocked.Count -gt 0) {
    "No se ha activado la caducidad de la contraseña de: " + (($blocked | ForEach-Object { "'$($_.Name)' ($($_.InUseReason))" }) -join '; ') + ". Revisa esas cuentas y activa la caducidad manualmente solo cuando sea seguro hacerlo (por ejemplo, tras planificar el cambio de contraseña en los servicios o tareas que la usan)."
  }
  else { $null }
}

function Test-Policy {
  Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $null -CurrentValue $PolicyMeta.CurrentValue -ValidValue:$PolicyMeta.IsValid
}

function Backup-Policy {
  # Only the accounts this run may change are saved (data minimisation). When the profile is applied: the enabled
  # accounts whose password never expires, including those that need a manual action now, because Set reads the
  # maximum password age again and may change them. In the copy taken before a restore: the accounts listed in the
  # backup being restored ($GroupMeta is the parameter of Invoke-Group). They are saved by SID, so renamed accounts
  # are restored too
  $selected = if ($Global:Info.Action -eq 'Restore') {
    $entries = ConvertFrom-PwdExpireBackup $GroupMeta.Backup[$PolicyInfo.Name]
    @(Get-PwdExpireLocalAccount | Where-Object { -not (Test-PwdExpireExcludedSid $_.Sid) } | Where-Object {
        $account = $_
        @($entries | Where-Object { if ($_.Sid) { $_.Sid -eq $account.Sid } else { $_.Name -ieq $account.Name } }).Count -gt 0
      })
  }
  else {
    @($PolicyMeta.Accounts | Where-Object { $_.NeverExpires })
  }
  $Backup[$PolicyInfo.Name] = [PSCustomObject]@{
    Format   = 2
    Accounts = @($selected | ForEach-Object { [PSCustomObject]@{ Sid = $_.Sid; Name = $_.Name; NeverExpires = [bool]$_.NeverExpires } })
  }
  Save-Backup
}

function Set-Policy {
  # Read the accounts again: an earlier policy of the group may have changed the maximum password age
  Initialize-Policy
  foreach ($account in @($PolicyMeta.Accounts | Where-Object { $_.NeverExpires -and -not $_.InUseReason })) {
    Set-PwdExpireNeverExpires -Name $account.Name -NeverExpires $false
  }
}

# Returns, for every backup entry, the current account it refers to (or $null if it no longer exists).
# Entries of the accounts managed by Windows are skipped
function Get-PwdExpireRestorePair {
  $entries = ConvertFrom-PwdExpireBackup $Backup[$PolicyInfo.Name]
  $current = @(Get-PwdExpireLocalAccount)
  foreach ($entry in $entries) {
    if ($entry.Sid -and (Test-PwdExpireExcludedSid $entry.Sid)) { continue }
    $match = @(if ($entry.Sid) { $current | Where-Object { $_.Sid -eq $entry.Sid } } else { $current | Where-Object { $_.Name -ieq $entry.Name } })
    if ($match.Count -gt 0 -and (Test-PwdExpireExcludedSid $match[0].Sid)) { continue }
    [PSCustomObject]@{ Entry = $entry; Account = $(if ($match.Count -gt 0) { $match[0] } else { $null }) }
  }
}

# Records the accounts of the backup that no longer exist and reports every account that cannot be restored as a
# manual action. It runs whenever the policy is restored or checked, so the result does not depend on whether
# another account still had to be restored
function Register-PwdExpireRestoreIssue {
  param([Parameter()][AllowEmptyCollection()][object[]]$Pairs = @())
  foreach ($pair in $Pairs) {
    if ($null -eq $pair.Account -and @($PolicyMeta.RestoreMissing) -notcontains $pair.Entry.Name) {
      Show-Warning "[$($PolicyInfo.Name)] La cuenta '$($pair.Entry.Name)' ya no existe, por lo que no se restaurará."
      $PolicyMeta.RestoreMissing = @($PolicyMeta.RestoreMissing) + @($pair.Entry.Name)
    }
  }
  $reasons = @()
  if (@($PolicyMeta.RestoreMissing).Count -gt 0) {
    $reasons += "las cuentas $((@($PolicyMeta.RestoreMissing) | ForEach-Object { "'$_'" }) -join ', ') ya no existen"
  }
  foreach ($sid in @($PolicyMeta.RestoreBlocked.Keys)) {
    $reasons += $PolicyMeta.RestoreBlocked[$sid]
  }
  if ($reasons.Count -gt 0) {
    Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason "No se ha restaurado la caducidad de la contraseña de todas las cuentas: $($reasons -join '; ')."
  }
}

# Records in RestoreBlocked the accounts whose restore would make the password expire while that could lock them out
# (for example, when restoring a copy taken before a restore): the same checks as when applying the profile are
# needed, because the account may be in use now. The check only runs when some account would be changed that way
function Update-PwdExpireRestoreBlocked {
  param([Parameter()][AllowEmptyCollection()][object[]]$Pairs = @())
  $toExpire = @($Pairs | Where-Object { $null -ne $_.Account -and $_.Account.NeverExpires -and -not $_.Entry.NeverExpires -and -not $PolicyMeta.RestoreBlocked.ContainsKey($_.Account.Sid) })
  if ($toExpire.Count -eq 0) { return }
  $usage = Get-PwdExpireUsage -Accounts @(Get-PwdExpireLocalAccount)
  foreach ($pair in $toExpire) {
    $reason = Get-PwdExpireBlockReason -Account $pair.Account -Usage $usage
    if ($reason) { $PolicyMeta.RestoreBlocked[$pair.Account.Sid] = "'$($pair.Account.Name)' ($reason)" }
  }
}

function Restore-Policy {
  $pairs = @(Get-PwdExpireRestorePair)
  Update-PwdExpireRestoreBlocked -Pairs $pairs
  foreach ($pair in $pairs) {
    if ($null -eq $pair.Account -or $pair.Account.NeverExpires -eq $pair.Entry.NeverExpires) { continue }
    if ($PolicyMeta.RestoreBlocked.ContainsKey($pair.Account.Sid)) { continue }
    Set-PwdExpireNeverExpires -Name $pair.Account.Name -NeverExpires $pair.Entry.NeverExpires
  }
  Register-PwdExpireRestoreIssue -Pairs $pairs
}

function Assert-Policy {
  switch ($Global:Info.Action) {
    "Set" {
      Initialize-Policy
      return [bool]$PolicyMeta.IsValid
    }
    "Restore" {
      # Every account saved in the backup that still exists must have its original flag again, except the ones
      # whose restore was skipped to avoid a lockout (they are reported as a manual action)
      # The blocked accounts are worked out here too, so that a restore whose only differences are blocked accounts
      # is not counted as a change
      $pairs = @(Get-PwdExpireRestorePair)
      Update-PwdExpireRestoreBlocked -Pairs $pairs
      Register-PwdExpireRestoreIssue -Pairs $pairs
      foreach ($pair in $pairs) {
        if ($null -eq $pair.Account -or $PolicyMeta.RestoreBlocked.ContainsKey($pair.Account.Sid)) { continue }
        if ($pair.Account.NeverExpires -ne $pair.Entry.NeverExpires) { return $false }
      }
      return $true
    }
  }
  return $true
}
