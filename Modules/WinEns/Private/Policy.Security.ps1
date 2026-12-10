###############################################################################
# Policy.Security.ps1
# Execution of security policies (secedit)
###############################################################################

# Translates an account name to its SID. Returns $null if the name cannot be translated
function Resolve-PrivilegeSetAccountSid {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Identity
  )
  try {
    return (New-Object System.Security.Principal.NTAccount($Identity)).Translate([System.Security.Principal.SecurityIdentifier]).Value
  }
  catch {
    Write-Verbose "No se ha podido convertir '$Identity' a su SID: $_"
    return $null
  }
}

# Converts an entry of a user right to its SID token (*S-1-...). Tokens that are already SIDs are returned as they
# are; $null if the account name cannot be translated
function ConvertTo-SidToken {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Identity
  )
  $token = $Identity.Trim()
  if ($token.StartsWith('*')) { return $token }
  $sid = Resolve-PrivilegeSetAccountSid -Identity $token
  if ($sid) { return "*$sid" }
  return $null
}

# Normalizes the entries of a user right (comma-separated text or list) into a sorted set of unique SID tokens.
# Returns Tokens (the set) and Unresolved (the account names that could not be translated). Unresolved names are
# kept in Tokens as they are, unless -RemoveUnresolved is given
function ConvertTo-NormalizedPrivilegeSet {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Source,
    [Parameter()]
    [switch]$RemoveUnresolved
  )

  # Lists that are not arrays (for example, from a configuration file) are tokenized as arrays
  if ($Source -is [System.Collections.IEnumerable] -and $Source -isnot [string] -and $Source -isnot [System.Array]) {
    # Copied element by element: @($Source) on the [object] parameter fails in PowerShell 7 ('Argument types do not
    # match') for a generic List[object]
    $copy = New-Object System.Collections.Generic.List[object]
    foreach ($element in $Source) { $copy.Add($element) }
    $Source = $copy.ToArray()
  }

  $tokens = New-Object System.Collections.Generic.List[string]
  $unresolved = New-Object System.Collections.Generic.List[string]
  # Shared tokenizer of PolicyCommon.ps1 (the set is sorted after translating the names)
  foreach ($item in (Get-PolicyValueToken -Source $Source)) {
    $sidToken = ConvertTo-SidToken -Identity $item
    if ($null -eq $sidToken) {
      $unresolved.Add($item)
      if ($RemoveUnresolved) { continue }
      $sidToken = $item
    }
    $tokens.Add($sidToken)
  }

  return [PSCustomObject]@{
    Tokens     = [string[]]@($tokens | Sort-Object -Unique)
    Unresolved = [string[]]@($unresolved)
  }
}

# Compares two normalized sets of SID tokens
function Test-PrivilegeSetEqual {
  param(
    [Parameter()]
    [AllowNull()]
    [AllowEmptyCollection()]
    [string[]]$Current,
    [Parameter()]
    [AllowNull()]
    [AllowEmptyCollection()]
    [string[]]$Expected
  )
  $currentItems = @(@($Current) | Where-Object { $_ } | Sort-Object -Unique)
  $expectedItems = @(@($Expected) | Where-Object { $_ } | Sort-Object -Unique)
  return (($currentItems -join ',') -eq ($expectedItems -join ','))
}

# Checks the syntax of an entry of a user right: a SID token or an account name without characters that could alter
# the template or the list (asterisk, equals sign, comma, quotes, brackets, control characters)
function Test-PrivilegeSetToken {
  param(
    [Parameter()]
    [AllowNull()]
    [string]$Token
  )
  if (-not $Token) { return $false }
  if ($Token -match '^\*S-1-\d+(-\d+)+$') { return $true }
  return ($Token -eq $Token.Trim() -and $Token -match '^[^\*=,"\[\]\x00-\x1F\x7F]+$')
}

# Evaluates a user right (PrivilegeSet). The entries of ToleratedValues (SIDs that may be present in addition to the
# expected ones) are ignored when present. Any entry that cannot be translated to a SID makes the policy non-compliant
function Test-PrivilegeSetCompliance {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter()]
    [AllowNull()]
    [object]$Current
  )

  $currentSet = ConvertTo-NormalizedPrivilegeSet -Source $Current
  $expectedSet = ConvertTo-NormalizedPrivilegeSet -Source $PolicyMeta.ExpectedValue
  $toleratedSet = ConvertTo-NormalizedPrivilegeSet -Source (Get-PropertyValue $PolicyMeta 'ToleratedValues') -RemoveUnresolved

  # A tolerated SID that is also expected must be present: it is only tolerated when it is not expected
  $tolerated = @($toleratedSet.Tokens | Where-Object { $expectedSet.Tokens -notcontains $_ })
  $present = @($currentSet.Tokens | Where-Object { $tolerated -contains $_ })
  $compared = @($currentSet.Tokens | Where-Object { $tolerated -notcontains $_ })

  return [PSCustomObject]@{
    IsValid             = ((Test-PrivilegeSetEqual -Current $compared -Expected $expectedSet.Tokens) -and $currentSet.Unresolved.Count -eq 0)
    Current             = $currentSet.Tokens
    Expected            = $expectedSet.Tokens
    Unresolved          = $currentSet.Unresolved
    Tolerated           = [string[]]$present
    ToleratedUnresolved = $toleratedSet.Unresolved
  }
}

# Returns the value that Set writes for a user right: the expected entries plus the tolerated entries that are
# present. RemoveUnknownPrivilegeSetEntries only applies here: expected names that cannot be translated are removed
# when it is enabled; otherwise the policy cannot be adjusted (throws)
function Get-PrivilegeSetValueToApply {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )

  $expectedSet = ConvertTo-NormalizedPrivilegeSet -Source $PolicyMeta.ExpectedValue
  if ($expectedSet.Unresolved.Count -gt 0) {
    $names = "'$($expectedSet.Unresolved -join "', '")'"
    if (-not (Get-PropertyValue $script:Config 'RemoveUnknownPrivilegeSetEntries')) {
      throw "No se ha podido convertir $names, presente en los valores esperados para la política, a su SID. Para poder ajustar la política, habilita 'RemoveUnknownPrivilegeSetEntries' en la configuración."
    }
    Show-Warning -Message "[$($PolicyMeta.Name)] Se omiten las entradas desconocidas de los valores esperados: $names." -NoConsole
    $expectedSet = ConvertTo-NormalizedPrivilegeSet -Source $PolicyMeta.ExpectedValue -RemoveUnresolved
  }

  $present = @((Get-PropertyValue $PolicyMeta 'ToleratedEntries') | Where-Object { $_ })
  return , [string[]]@(@($expectedSet.Tokens) + $present | Where-Object { $_ } | Sort-Object -Unique)
}

# Returns the valid range of an integer setting of the security policy, or $null if the setting is not an integer.
# These are the limits accepted by Windows, not the limits of the profile: an original value that does not comply
# with the profile (for example, a lockout threshold of 0) must still be restorable
function Get-SecurityValueRange {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Area,
    [Parameter(Mandatory = $true)]
    [string]$Property
  )

  if ($Area -eq 'Event Audit') { return @{ Minimum = 0; Maximum = 3 } }
  if ($Area -eq 'System Access') {
    # Account names, not integers
    if ($Property -in @('NewAdministratorName', 'NewGuestName')) { return $null }
    $ranges = @{
      MinimumPasswordAge           = @(0, 998)
      MaximumPasswordAge           = @(-1, 999)
      MinimumPasswordLength        = @(0, 128)
      PasswordComplexity           = @(0, 1)
      PasswordHistorySize          = @(0, 24)
      LockoutBadCount              = @(0, 999)
      ResetLockoutCount            = @(0, 99999)
      LockoutDuration              = @(-1, 99999)
      RequireLogonToChangePassword = @(0, 1)
      ForceLogoffWhenHourExpire    = @(0, 1)
      ClearTextPassword            = @(0, 1)
      LSAAnonymousNameLookup       = @(0, 1)
      EnableAdminAccount           = @(0, 1)
      EnableGuestAccount           = @(0, 1)
    }
    if ($ranges.ContainsKey($Property)) { return @{ Minimum = $ranges[$Property][0]; Maximum = $ranges[$Property][1] } }
  }
  return @{ Minimum = [int]::MinValue; Maximum = [int]::MaxValue }
}

# Checks that a value can be written to the setting of a security policy, by area: integers within the range accepted
# by Windows, SID tokens or account names for user rights, 'type,data' with the type of the policy for registry values.
# Values come from the catalog, the configuration or a backup file. Returns the problem found, or $null if it is valid
function Get-SecurityValueProblem {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )

  if (-not (Test-SecurityTemplateEntry -Property $PolicyMeta.Property -Value $Value)) {
    return "el valor '$Value' contiene caracteres no permitidos o tiene un formato no válido para '$($PolicyMeta.Property)'"
  }
  if ($null -eq $Value) { return $null }

  switch ($PolicyMeta.Area) {
    'Privilege Rights' {
      foreach ($token in (Get-PolicyValueToken -Source $Value)) {
        if (-not (Test-PrivilegeSetToken -Token $token)) {
          return "'$token' no es un SID ni un nombre de cuenta válido"
        }
      }
    }
    'Registry Values' {
      $text = if ($Value -is [System.Collections.IEnumerable] -and $Value -isnot [string]) { ($Value | ForEach-Object { "$_" }) -join ',' } else { "$Value" }
      if ($text -notmatch '^(\d+),') {
        return "'$text' no tiene el formato 'tipo,valor'"
      }
      $valueType = $Matches[1]
      $expectedText = (@($PolicyMeta.ExpectedValue) | ForEach-Object { "$_" }) -join ','
      if ($expectedText -match '^(\d+),' -and $Matches[1] -ne $valueType) {
        return "el tipo del valor '$text' no coincide con el de la política ($($Matches[1]))"
      }
    }
    default {
      $range = Get-SecurityValueRange -Area $PolicyMeta.Area -Property $PolicyMeta.Property
      if ($null -eq $range) { return $null }
      $number = ConvertTo-PolicyNumber $Value
      if ($null -eq $number) {
        return "'$Value' no es un número entero"
      }
      if ($number -lt $range.Minimum -or $number -gt $range.Maximum) {
        return "'$Value' está fuera del intervalo válido ($($range.Minimum) a $($range.Maximum))"
      }
    }
  }
  return $null
}

# Builds the backup entry of a security policy (format 3). Value is the current value as shown (normalized for user
# rights) and Raw the exported text of a user right, which keeps the entries that could not be translated
function New-SecurityBackupEntry {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )
  $raw = if (Test-HasProperty $PolicyMeta 'RawCurrentValue') { $PolicyMeta.RawCurrentValue } else { $PolicyMeta.CurrentValue }
  return [ordered]@{
    WinEnsBackupEntry = 3
    Value             = $PolicyMeta.CurrentValue
    Exists            = ($null -ne $raw)
    Area              = $PolicyMeta.Area
    Property          = $PolicyMeta.Property
    Raw               = if ($PolicyMeta.Area -eq 'Privilege Rights' -and $null -ne $raw) { "$raw" } else { $null }
  }
}

# Reads a backup entry of a security policy: format 3 or the plain value of version 2.0.0
function ConvertFrom-SecurityBackupEntry {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Entry
  )
  if ($Entry -is [System.Collections.IDictionary] -and $Entry.Contains('WinEnsBackupEntry')) {
    $value = $Entry['Value']
    return [PSCustomObject]@{
      Format   = 3
      Value    = $value
      Exists   = if ($Entry.Contains('Exists')) { [bool]$Entry['Exists'] -and $null -ne $value } else { $null -ne $value }
      Area     = $Entry['Area']
      Property = $Entry['Property']
      Raw      = $Entry['Raw']
    }
  }
  return [PSCustomObject]@{
    Format   = 2
    Value    = $Entry
    Exists   = ($null -ne $Entry)
    Area     = $null
    Property = $null
    Raw      = $null
  }
}

# True if the backup entry was taken from the same setting that the policy defines now. Entries of version 2.0.0 do
# not record it
function Test-SecurityBackupTarget {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$Entry,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )
  if ($Entry.Area -and $Entry.Area -ne $PolicyMeta.Area) { return $false }
  if ($Entry.Property -and $Entry.Property -ne $PolicyMeta.Property) { return $false }
  return $true
}

# Prepares the value of a backup entry for restoring it: Value (what is written and compared), Problem (the reason
# why the entry is not valid, or $null) and Unresolved (account names of a user right that no longer exist, which are
# not written)
function Get-SecurityRestoreTarget {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$Entry
  )

  $result = [PSCustomObject]@{ Value = $Entry.Value; Problem = $null; Unresolved = [string[]]@() }
  if (-not $Entry.Exists) { $result.Value = $null }

  if ($PolicyMeta.Area -ne 'Privilege Rights') {
    $result.Problem = Get-SecurityValueProblem -PolicyMeta $PolicyMeta -Value $result.Value
    return $result
  }

  # User rights: the exported text keeps the entries that could not be translated when the backup was taken
  $source = if ($Entry.Exists -and $Entry.Raw -is [string] -and $Entry.Raw.Trim()) { $Entry.Raw } else { $result.Value }
  $problem = Get-SecurityValueProblem -PolicyMeta $PolicyMeta -Value $source
  if ($problem) {
    $result.Problem = $problem
    return $result
  }
  $set = ConvertTo-NormalizedPrivilegeSet -Source $source -RemoveUnresolved
  $result.Value = $set.Tokens
  $result.Unresolved = $set.Unresolved
  return $result
}

# True if the policy already has the value of the backup. User rights are compared as sets of SIDs
function Test-SecurityRestoreMatch {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$Target
  )
  if ($PolicyMeta.Area -eq 'Privilege Rights') {
    $currentSet = ConvertTo-NormalizedPrivilegeSet -Source $PolicyMeta.CurrentValue
    return (Test-PrivilegeSetEqual -Current $currentSet.Tokens -Expected $Target.Value)
  }
  return (Test-PolicyValueEqual -Current $PolicyMeta.CurrentValue -Expected $Target.Value)
}

# True if the policy is a justified exception without an alternative value (PolicyExceptions): it is not adjusted
# nor restored
function Test-SecurityExceptionSkip {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )
  $exception = Get-PropertyValue $PolicyMeta 'Exception'
  return ($null -ne $exception -and -not [bool](Get-PropertyValue $exception 'HasValue'))
}

# Handles the execution of security policies using secedit
function Invoke-SecurityPolicy {
  param (
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyInfo,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter(Mandatory = $true)]
    [System.Collections.IDictionary]$Backup,
    [Parameter(Mandatory = $true)]
    [ValidateSet('Initialize', 'Test', 'Backup', 'Set', 'Restore', 'Assert', 'RestorePending')]
    [string]$Action
  )

  # Exports the security policy once and caches it in $script:SecpolLines. The cache is cleared after
  # every change (Invoke-SecurityTemplate) and before every validation iteration.
  # The helpers below stay nested: they read $GroupName, $PolicyInfo and $PolicyMeta of this call
  function Read-Secpol {
    if ($null -eq $script:SecpolLines) {
      try {
        $script:SecpolLines = Export-SecurityPolicyLines
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Error al exportar la configuración de seguridad del sistema: $_"
        return $false
      }
    }
    return $true
  }

  # Writes a single setting of the policy area, validating it first
  function Set-SecurityPolicyValue {
    param(
      [AllowNull()]
      [object]$Value
    )
    $problem = Get-SecurityValueProblem -PolicyMeta $PolicyMeta -Value $Value
    if ($problem) {
      throw "El valor no es válido: $problem."
    }
    $settings = [ordered]@{}
    $settings[$PolicyMeta.Property] = $Value
    Invoke-SecurityTemplate -Area $PolicyMeta.Area -Settings $settings
  }

  # Account names of a user right in the backup that no longer exist: they are not restored and are reported
  function Add-UnresolvedRestoreAction {
    param(
      [AllowNull()]
      [AllowEmptyCollection()]
      [string[]]$Names
    )
    $list = @(@($Names) | Where-Object { $_ })
    if ($list.Count -eq 0) { return }
    Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason "La copia de respaldo contiene cuentas que no existen en el equipo ('$($list -join "', '")'), por lo que no se restaurarán."
  }

  if (-not $PolicyMeta.Initialized -and $Action -ne "Initialize") {
    Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no ha sido inicializada, por lo que no se ejecutará la acción." -NoConsole
    return
  }

  switch ($Action) {
    "Initialize" {
      if (-not (Read-Secpol)) { return }

      # Get the current value of the property, keeping the exported text for the backup
      $rawValue = Get-SecurityPolicyLineValue -Lines $script:SecpolLines -Property $PolicyMeta.Property
      $PolicyMeta.CurrentValue = $rawValue
      $PolicyMeta | Add-Member -NotePropertyName RawCurrentValue -NotePropertyValue $rawValue -Force
      $PolicyMeta | Add-Member -NotePropertyName UnresolvedEntries -NotePropertyValue ([string[]]@()) -Force
      $PolicyMeta | Add-Member -NotePropertyName ToleratedEntries -NotePropertyValue ([string[]]@()) -Force

      $PolicyMeta.IsValid = $false
      if ($PolicyMeta.ComparisonMethod -eq 'PrivilegeSet') {
        # Never stops the execution: entries that cannot be translated make the policy non-compliant
        $result = Test-PrivilegeSetCompliance -PolicyMeta $PolicyMeta -Current $rawValue
        $PolicyMeta.IsValid = $result.IsValid
        $PolicyMeta.UnresolvedEntries = $result.Unresolved
        $PolicyMeta.ToleratedEntries = $result.Tolerated
        if ($null -ne $rawValue) {
          $PolicyMeta.CurrentValue = $result.Current -join ","
        }
        $PolicyMeta.ExpectedValue = ($result.Expected -join ",")

        if ($result.Unresolved.Count -gt 0) {
          Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] No se han podido convertir a su SID las entradas '$($result.Unresolved -join "', '")' presentes en '$($PolicyMeta.Property)': la política no cumple con el perfil." -NoConsole
        }
        if ($result.Tolerated.Count -gt 0) {
          Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] Entradas toleradas presentes además de las esperadas: $($result.Tolerated -join ', ')." -NoConsole
        }
        if ($result.ToleratedUnresolved.Count -gt 0) {
          Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] No se han podido convertir a su SID las entradas toleradas '$($result.ToleratedUnresolved -join "', '")', por lo que no se tienen en cuenta." -NoConsole
        }
      }
      else {
        try {
          $PolicyMeta.IsValid = [bool](Test-PolicyCompliance -PolicyMeta $PolicyMeta -Value $rawValue)
        }
        catch {
          if (Test-WinEnsExit $_) { throw }
          Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] $($_.Exception.Message)"
          return
        }
      }

      $PolicyMeta.Initialized = $true
    }
    "Test" {
      Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $PolicyMeta.ExpectedValue -CurrentValue $PolicyMeta.CurrentValue -ValidValue:($PolicyMeta.IsValid) -PolicyMeta $PolicyMeta
    }
    "Backup" {
      # Backup
      Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Creando copia de respaldo..." -NoConsole
      $Backup[$PolicyInfo.Name] = New-SecurityBackupEntry -PolicyMeta $PolicyMeta
      Save-Backup -GroupName $GroupName -PolicyName $PolicyInfo.Name
    }
    "Set" {
      if (Test-SecurityExceptionSkip -PolicyMeta $PolicyMeta) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política es una excepción justificada, por lo que no se ajustará." -NoConsole
      }
      elseif ($PolicyMeta.IsValid) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política ya cumplía con el perfil."
      }
      else {
        # Apply only this setting, with a minimal template and a temporary database
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Ajustando política..." -NoConsole
        try {
          $value = if ($PolicyMeta.ComparisonMethod -eq 'PrivilegeSet') { Get-PrivilegeSetValueToApply -PolicyMeta $PolicyMeta } else { $PolicyMeta.ExpectedValue }
          Set-SecurityPolicyValue -Value $value
          Show-Success "[$GroupName] [$($PolicyInfo.Name)] Política ajustada correctamente."
        }
        catch {
          if (Test-WinEnsExit $_) { throw }
          Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No se ha podido ajustar la política: $_"
          return
        }
      }
    }
    "Restore" {
      if (Test-SecurityExceptionSkip -PolicyMeta $PolicyMeta) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política es una excepción justificada, por lo que no se restaurará." -NoConsole
        return
      }
      $entry = ConvertFrom-SecurityBackupEntry -Entry $Backup[$PolicyInfo.Name]
      if (-not (Test-SecurityBackupTarget -Entry $entry -PolicyMeta $PolicyMeta)) {
        # The backup was taken from another setting: writing it to the current one would change something else
        Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La definición de la política ha cambiado desde la copia, por lo que no se restaurará."
        Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason 'La definición de la política ha cambiado desde la copia'
        return
      }
      $target = Get-SecurityRestoreTarget -PolicyMeta $PolicyMeta -Entry $entry
      if ($target.Problem) {
        Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] La copia de respaldo contiene un valor no válido: $($target.Problem)."
        return
      }
      Add-UnresolvedRestoreAction -Names $target.Unresolved

      if (Test-SecurityRestoreMatch -PolicyMeta $PolicyMeta -Target $target) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política ya tenía el valor original. No se realizará ninguna acción."
      }
      elseif (-not $entry.Exists -and $PolicyMeta.Area -ne 'Privilege Rights') {
        # secedit cannot remove a setting from the policy: an empty value is only meaningful for user rights
        Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no tenía un valor definido originalmente y no se puede eliminar con secedit, por lo que se mantiene el valor actual."
      }
      else {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Restaurando copia de respaldo..." -NoConsole
        Register-AppliedChange
        try {
          Set-SecurityPolicyValue -Value $target.Value
          Show-Success "[$GroupName] [$($PolicyInfo.Name)] Copia de respaldo restaurada."
        }
        catch {
          if (Test-WinEnsExit $_) { throw }
          Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No se ha podido restaurar la copia de respaldo: $_"
          return
        }
      }
    }
    "RestorePending" {
      if (Test-SecurityExceptionSkip -PolicyMeta $PolicyMeta) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política es una excepción justificada, por lo que no se restaurará." -NoConsole
        $PolicyMeta | Add-Member -NotePropertyName RestorePending -NotePropertyValue $false -Force
        $PolicyMeta | Add-Member -NotePropertyName RestoreUnavailable -NotePropertyValue $false -Force
        return
      }
      $entry = ConvertFrom-SecurityBackupEntry -Entry $Backup[$PolicyInfo.Name]
      if (-not (Test-SecurityBackupTarget -Entry $entry -PolicyMeta $PolicyMeta)) {
        Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $true -Unavailable -Reason 'La definición de la política ha cambiado desde la copia'
        return
      }
      $target = Get-SecurityRestoreTarget -PolicyMeta $PolicyMeta -Entry $entry
      if ($target.Problem) {
        # Checked before anything is changed. When the execution continues (StopOnProfileError disabled), the
        # policy is not restored
        Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] La copia de respaldo contiene un valor no válido: $($target.Problem)."
        Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $true -Unavailable -Reason 'La copia de respaldo contiene un valor no válido, por lo que no se restaurará.'
        return
      }
      Add-UnresolvedRestoreAction -Names $target.Unresolved

      $pending = -not (Test-SecurityRestoreMatch -PolicyMeta $PolicyMeta -Target $target)
      if ($pending -and -not $entry.Exists -and $PolicyMeta.Area -ne 'Privilege Rights') {
        # secedit cannot remove a setting from the policy: an empty value is only meaningful for user rights
        $reason = 'La política no tenía un valor definido originalmente y no se puede eliminar con secedit, por lo que se mantiene el valor actual.'
        Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] $reason"
        Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $true -Unavailable -Reason $reason
        return
      }
      Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $pending
    }
    "Assert" {
      Invoke-SecurityPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Initialize"
      switch (Get-PropertyValue $script:Info 'Action') {
        "Set" {
          if (-not $PolicyMeta.IsValid -and -not (Test-SecurityExceptionSkip -PolicyMeta $PolicyMeta)) {
            $script:AnyPolicyNotValidated = $true
            Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política se encuentra desajustada. Reintentando..."
            Invoke-SecurityPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Set"
          }
        }
        "Restore" {
          if (Test-SecurityExceptionSkip -PolicyMeta $PolicyMeta) { return }
          $entry = ConvertFrom-SecurityBackupEntry -Entry $Backup[$PolicyInfo.Name]
          # Entries that were not restored because they are not valid were already reported
          if (-not (Test-SecurityBackupTarget -Entry $entry -PolicyMeta $PolicyMeta)) { return }
          $target = Get-SecurityRestoreTarget -PolicyMeta $PolicyMeta -Entry $entry
          if ($target.Problem) { return }
          $restorable = $entry.Exists -or $PolicyMeta.Area -eq 'Privilege Rights'
          if ($restorable -and -not (Test-SecurityRestoreMatch -PolicyMeta $PolicyMeta -Target $target)) {
            $script:AnyPolicyNotValidated = $true
            Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no tiene el valor original. Reintentando..."
            Invoke-SecurityPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Restore"
          }
        }
      }
    }
    Default {
      Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Acción '$($Action)' no soportada."
      return
    }
  }
}
