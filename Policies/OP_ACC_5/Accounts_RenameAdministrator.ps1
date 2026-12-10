###############################################################################
# Accounts_RenameAdministrator.ps1
# Cuentas: cambiar el nombre de la cuenta de administrador
###############################################################################
# The built-in account is found by its well-known RID (-500), whatever its current name. The new name comes from the
# configuration key named in ConfigValueKey; the tool never ships a fixed name (a published name would help an
# attacker as much as the default one). With the key set, the account must have that name and Set renames it. With the
# key empty, the account only needs a name other than the defaults of Windows, and Set reports a manual action.
# The account is not renamed while a service, a scheduled task with a stored password or the automatic logon uses it
# by name: they would stop working.
# Accounts_RenameAdministrator.ps1 and Accounts_RenameGuest.ps1 share the same code; only $PolicyMeta differs.

[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name                 = 'Accounts_RenameAdministrator'
  Description          = 'Cuentas: cambiar el nombre de la cuenta de administrador'
  Type                 = 'Custom'
  EnsMeasure           = 'op.exp.2'
  Reference            = 'CCN-STIC-599AB25 7.2.2'
  Source               = 'Guía'
  # Configuration key with the new name ('' = no name chosen). Initialize-Policy reads it at runtime
  ConfigValueKey       = 'AdministratorAccountName'
  # Key of the other built-in account: both accounts cannot get the same name
  OtherConfigValueKey  = 'GuestAccountName'
  # Well-known RID of the built-in account and names that Windows gives it (Spanish and English installations)
  AccountRid           = 500
  AccountLabel         = 'administrador'
  DefaultNames         = @('Administrador', 'Administrator')
  IsValid              = $null
  CurrentValue         = $null
  ConfiguredName       = $null
  AccountSid           = $null
  AccountName          = $null
  RequiresManualAction = $false
  ManualActionOnly     = $false
  ManualActionReason   = $null
  # Shown by the engine before the policy is applied
  SetNotice            = $null
}

# Local user accounts (module helper in LocalAccounts.ps1, read through ADSI): Sid, Name, Enabled...
function Get-AccountRenameLocalAccount {
  Get-WinEnsLocalAccount
}

# Names of the local groups (a user cannot take the name of a group)
function Get-AccountRenameLocalGroupName {
  $computer = [ADSI]"WinNT://$env:COMPUTERNAME,computer"
  $children = $computer.psbase.Children
  [void]$children.SchemaFilter.Add('Group')
  foreach ($entry in $children) { [string]$entry.Name.Value }
}

# SID -> reason for the local accounts used by services, scheduled tasks with a stored password or the automatic logon
# (module helper in LocalAccounts.ps1). Throws if a source cannot be read
function Get-AccountRenameUsage {
  param(
    [Parameter(Mandatory = $true)]
    [AllowEmptyCollection()]
    [object[]]$Accounts
  )
  return (Get-WinEnsAccountsInUse -Accounts $Accounts -AutoLogonUser (Get-WinEnsAutoLogonUser))
}

# Renames a local account, found by its SID
function Set-AccountRenameName {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Sid,
    [Parameter(Mandatory = $true)]
    [string]$OldName,
    [Parameter(Mandatory = $true)]
    [string]$NewName
  )
  if (Get-Command -Name Rename-LocalUser -ErrorAction SilentlyContinue) {
    Rename-LocalUser -SID $Sid -NewName $NewName -ErrorAction Stop
  }
  else {
    $user = [ADSI]"WinNT://$env:COMPUTERNAME/$OldName,user"
    $user.psbase.Rename($NewName)
  }
}

# The built-in account with the given RID among the local accounts, or $null
function Find-AccountRenameBuiltin {
  param(
    [Parameter(Mandatory = $true)]
    [AllowEmptyCollection()]
    [object[]]$Accounts,
    [Parameter(Mandatory = $true)]
    [int]$Rid
  )
  foreach ($account in $Accounts) {
    if ($null -ne $account -and "$($account.Sid)" -match "\AS-1-5-21-\d+-\d+-\d+-$Rid\z") { return $account }
  }
  return $null
}

# Why a text cannot be the name of a local account, or $null when it can
function Get-AccountRenameNameProblem {
  param(
    [Parameter()]
    [AllowNull()]
    [AllowEmptyString()]
    [string]$Name
  )
  if (-not $Name) { return 'está vacío' }
  if ($Name.Length -gt 20) { return 'tiene más de 20 caracteres' }
  if ($Name -match '[\x00-\x1F"/\\\[\]:;|=,+*?<>@]') { return 'contiene caracteres no permitidos (" / \ [ ] : ; | = , + * ? < > @ o de control)' }
  if ($Name -match '\A[.\s]+\z') { return 'solo tiene puntos o espacios' }
  return $null
}

# Why the configured name cannot be given to the account now, or $null. -Accounts are the local accounts
function Get-AccountRenameBlockReason {
  param(
    [Parameter(Mandatory = $true)]
    [AllowEmptyCollection()]
    [object[]]$Accounts,
    [Parameter(Mandatory = $true)]
    [object]$Account,
    [Parameter(Mandatory = $true)]
    [string]$NewName
  )
  $key = $PolicyMeta.ConfigValueKey
  $problem = Get-AccountRenameNameProblem -Name $NewName
  if ($problem) { return "El nombre '$NewName' de $key no es válido: $problem. Corrígelo en config.json." }
  $otherName = "$(Get-PropertyValue $script:Config $PolicyMeta.OtherConfigValueKey)".Trim()
  if ($otherName -and $otherName -ieq $NewName) {
    return "$key y $($PolicyMeta.OtherConfigValueKey) tienen el mismo nombre ('$NewName'): elige un nombre distinto para cada cuenta en config.json."
  }
  foreach ($other in $Accounts) {
    if ($null -ne $other -and "$($other.Sid)" -ne "$($Account.Sid)" -and "$($other.Name)" -ieq $NewName) {
      return "Ya existe otra cuenta local llamada '$NewName': elige otro nombre en $key (config.json)."
    }
  }
  try {
    foreach ($group in @(Get-AccountRenameLocalGroupName)) {
      if ("$group" -ieq $NewName) { return "Ya existe un grupo local llamado '$NewName': elige otro nombre en $key (config.json)." }
    }
    $inUse = Get-AccountRenameUsage -Accounts $Accounts
    if ($inUse.ContainsKey("$($Account.Sid)")) {
      return "No se cambia el nombre de '$($Account.Name)' porque $($inUse["$($Account.Sid)"]): dejaría de funcionar. Cambia antes esa configuración y renombra la cuenta (o vuelve a aplicar el perfil)."
    }
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    return "No se ha podido comprobar si la cuenta '$($Account.Name)' se usa en servicios, tareas programadas o el inicio de sesión automático ($_): renómbrala manualmente cuando sea seguro hacerlo."
  }
  return $null
}

# Converts the backup value into { Sid; Name }, or $null when the backup recorded that the account did not exist.
# Throws if the backup is not valid
function ConvertFrom-AccountRenameBackup {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )
  if ("$(Get-PropertyValue $Value 'Format')" -ne 'AccountRename') { throw "La copia de respaldo no contiene valores válidos para esta política." }
  $sid = Get-PropertyValue $Value 'Sid'
  $name = Get-PropertyValue $Value 'Name'
  if ($null -eq $sid -and $null -eq $name) { return $null }
  if ("$sid" -notmatch "\AS-1-5-21-\d+-\d+-\d+-$($PolicyMeta.AccountRid)\z" -or $name -isnot [string] -or (Get-AccountRenameNameProblem -Name $name)) {
    throw "La copia de respaldo contiene una entrada no válida."
  }
  return [PSCustomObject]@{ Sid = "$sid"; Name = $name }
}

# Why the backup cannot be restored now, or $null. -Entry is the converted backup, -Accounts the local accounts
function Get-AccountRenameRestoreProblem {
  param(
    [Parameter(Mandatory = $true)]
    [object]$Entry,
    [Parameter(Mandatory = $true)]
    [AllowEmptyCollection()]
    [object[]]$Accounts
  )
  $account = $null
  foreach ($candidate in $Accounts) { if ($null -ne $candidate -and "$($candidate.Sid)" -eq $Entry.Sid) { $account = $candidate } }
  if ($null -eq $account) { return "La cuenta integrada de $($PolicyMeta.AccountLabel) ($($Entry.Sid)) ya no existe, por lo que no se puede restaurar su nombre." }
  foreach ($other in $Accounts) {
    if ($null -ne $other -and "$($other.Sid)" -ne $Entry.Sid -and "$($other.Name)" -ieq $Entry.Name) {
      return "No se puede devolver a la cuenta '$($account.Name)' su nombre original '$($Entry.Name)': ya lo usa otra cuenta local."
    }
  }
  return $null
}

function Initialize-Policy {
  $key = $PolicyMeta.ConfigValueKey
  $configured = "$(Get-PropertyValue $script:Config $key)".Trim()
  $PolicyMeta.ConfiguredName = if ($configured) { $configured } else { $null }
  $PolicyMeta.SetNotice = $null
  $accounts = @(Get-AccountRenameLocalAccount)
  $account = Find-AccountRenameBuiltin -Accounts $accounts -Rid $PolicyMeta.AccountRid
  $reason = $null
  if ($null -eq $account) {
    $PolicyMeta.AccountSid = $null
    $PolicyMeta.AccountName = $null
    $PolicyMeta.IsValid = $false
    $PolicyMeta.CurrentValue = 'No se ha encontrado la cuenta integrada'
    $reason = "No se ha encontrado la cuenta integrada de $($PolicyMeta.AccountLabel) (RID $($PolicyMeta.AccountRid)): revisa las cuentas locales del equipo."
  }
  else {
    $PolicyMeta.AccountSid = "$($account.Sid)"
    $PolicyMeta.AccountName = "$($account.Name)"
    $PolicyMeta.CurrentValue = $PolicyMeta.AccountName
    if ($PolicyMeta.ConfiguredName) {
      # Windows compares account names without case
      $PolicyMeta.IsValid = ($PolicyMeta.AccountName -ieq $PolicyMeta.ConfiguredName)
      if (-not $PolicyMeta.IsValid -and (Get-PropertyValue $script:Info 'Action') -eq 'Set') {
        $reason = Get-AccountRenameBlockReason -Accounts $accounts -Account $account -NewName $PolicyMeta.ConfiguredName
        if (-not $reason) {
          $PolicyMeta.SetNotice = "Se cambiará el nombre de la cuenta integrada de $($PolicyMeta.AccountLabel) de '$($PolicyMeta.AccountName)' a '$($PolicyMeta.ConfiguredName)'. A partir de entonces habrá que usar el nuevo nombre para iniciar sesión con ella."
        }
      }
    }
    else {
      $PolicyMeta.IsValid = (@($PolicyMeta.DefaultNames) -notcontains $PolicyMeta.AccountName)
      if (-not $PolicyMeta.IsValid) {
        $reason = "Indica un nombre en config.json ($key) para cambiar el nombre de la cuenta integrada de $($PolicyMeta.AccountLabel) (ahora '$($PolicyMeta.AccountName)'), o cámbialo manualmente a uno que no sea el predeterminado de Windows."
      }
    }
  }
  $PolicyMeta.RequiresManualAction = ($null -ne $reason)
  # Nothing is changed in those cases: the policy is only reported as a manual action
  $PolicyMeta.ManualActionOnly = ($null -ne $reason)
  $PolicyMeta.ManualActionReason = $reason
}

function Test-Policy {
  $expected = if ($PolicyMeta.ConfiguredName) {
    "'$($PolicyMeta.ConfiguredName)' ($($PolicyMeta.ConfigValueKey))"
  }
  else {
    'Distinto de ' + ((@($PolicyMeta.DefaultNames) | ForEach-Object { "'$_'" }) -join ' y ')
  }
  Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $expected -CurrentValue $PolicyMeta.CurrentValue -ValidValue:$PolicyMeta.IsValid -PolicyMeta $PolicyMeta
}

function Backup-Policy {
  # The account is saved by SID, so that it is found again whatever its name
  $Backup[$PolicyInfo.Name] = [PSCustomObject]@{
    Format = 'AccountRename'
    Sid    = $PolicyMeta.AccountSid
    Name   = $PolicyMeta.AccountName
  }
  Save-Backup -GroupName $GroupName -PolicyName $PolicyInfo.Name
}

function Set-Policy {
  # Read the accounts again: another policy of the group may have renamed an account
  Initialize-Policy
  if ($PolicyMeta.IsValid -or $PolicyMeta.ManualActionOnly -or -not $PolicyMeta.ConfiguredName -or -not $PolicyMeta.AccountSid) { return }
  Set-AccountRenameName -Sid $PolicyMeta.AccountSid -OldName $PolicyMeta.AccountName -NewName $PolicyMeta.ConfiguredName
}

function Restore-Policy {
  $entry = ConvertFrom-AccountRenameBackup $Backup[$PolicyInfo.Name]
  if ($null -eq $entry) { return }
  $accounts = @(Get-AccountRenameLocalAccount)
  $problem = Get-AccountRenameRestoreProblem -Entry $entry -Accounts $accounts
  if ($problem) {
    Show-Warning "[$($PolicyInfo.Name)] $problem"
    Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason $problem
    return
  }
  $account = Find-AccountRenameBuiltin -Accounts $accounts -Rid $PolicyMeta.AccountRid
  if ($null -ne $account -and "$($account.Sid)" -eq $entry.Sid -and "$($account.Name)" -cne $entry.Name) {
    Set-AccountRenameName -Sid $entry.Sid -OldName "$($account.Name)" -NewName $entry.Name
  }
}

function Assert-Policy {
  switch ($script:Info.Action) {
    "Set" {
      Initialize-Policy
      return [bool]$PolicyMeta.IsValid
    }
    "Restore" {
      $entry = ConvertFrom-AccountRenameBackup $Backup[$PolicyInfo.Name]
      if ($null -eq $entry) { return $true }
      $accounts = @(Get-AccountRenameLocalAccount)
      foreach ($account in $accounts) {
        if ($null -ne $account -and "$($account.Sid)" -eq $entry.Sid -and "$($account.Name)" -ceq $entry.Name) { return $true }
      }
      $problem = Get-AccountRenameRestoreProblem -Entry $entry -Accounts $accounts
      if ($problem) {
        # Nothing the tool can restore: reported as a manual action, never retried
        $PolicyMeta | Add-Member -NotePropertyName RestoreUnavailable -NotePropertyValue $true -Force
        $PolicyMeta | Add-Member -NotePropertyName RestoreUnavailableReason -NotePropertyValue $problem -Force
      }
      return $false
    }
  }
  return $true
}
