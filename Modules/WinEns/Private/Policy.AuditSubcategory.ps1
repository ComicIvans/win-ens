###############################################################################
# Policy.AuditSubcategory.ps1
# Execution of advanced audit policy subcategories (auditpol)
#
# NOT validated on a real machine: auditpol needs elevation, so neither the parsing of a real 'auditpol /backup' file
# (encoding, per-user rows, whether every subcategory is listed, also those without auditing) nor 'auditpol /set' have
# been run by the tests, which mock auditpol.exe and the helpers below
###############################################################################

# Cached output of 'auditpol /backup' (lines of the CSV file), read once per run like $script:SecpolLines. It is
# cleared after every change (Set-AuditSubcategorySetting). Declared here because StrictMode throws when a variable
# that was never assigned is read
$script:AuditPolicyLines = $null

# Names of the settings of a subcategory, in the order of their numeric value in the 'Setting Value' column of
# auditpol: 0 no auditing, 1 success, 2 failure, 3 success and failure
function Get-AuditSettingNames {
  return , @('NoAuditing', 'Success', 'Failure', 'SuccessAndFailure')
}

# Converts a setting (one of the names above, case-insensitive, or its number 0..3) to its number. Returns $null if
# it is not a valid setting
function ConvertTo-AuditSettingNumber {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )
  if ($null -eq $Value -or $Value -is [bool]) { return $null }
  if ($Value -is [string]) {
    $names = Get-AuditSettingNames
    for ($i = 0; $i -lt $names.Count; $i++) {
      if ($Value.Trim() -ieq $names[$i]) { return $i }
    }
  }
  $number = ConvertTo-PolicyNumber $Value
  if ($null -ne $number -and $number -ge 0 -and $number -le 3) { return [int]$number }
  return $null
}

# Converts a setting (name or number) to its name. Returns $null if it is not a valid setting
function ConvertTo-AuditSettingName {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )
  $number = ConvertTo-AuditSettingNumber $Value
  if ($null -eq $number) { return $null }
  $names = Get-AuditSettingNames
  return $names[$number]
}

# Spanish text of a setting (name or number) for the reports. Returns $null for $null (shown as N/A) and the value as
# text if it is not a valid setting
function Get-AuditSettingLabel {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )
  if ($null -eq $Value) { return $null }
  switch (ConvertTo-AuditSettingNumber $Value) {
    0 { return 'Sin auditoría' }
    1 { return 'Aciertos' }
    2 { return 'Errores' }
    3 { return 'Aciertos y errores' }
  }
  return "$Value"
}

# True if the text is the GUID of a subcategory with braces ({0CCE923F-69AE-11D9-BED3-505054503030}). It is checked
# before the GUID is passed to auditpol: it may come from a backup file
function Test-AuditSubcategoryGuid {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Guid
  )
  if ($Guid -isnot [string]) { return $false }
  return ($Guid -match '\A\{[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}\}\z')
}

# Reads the CSV file written by auditpol and returns its lines. The encoding is detected from the bytes (UTF-16 with
# or without BOM, UTF-8 with BOM, otherwise UTF-8): only GUIDs and digits are read, which are ASCII in every encoding,
# so a localised name decoded with the wrong code page does not matter
function Read-AuditPolicyBackupFile {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path
  )
  [byte[]]$bytes = [System.IO.File]::ReadAllBytes($Path)
  if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) {
    $text = [System.Text.Encoding]::Unicode.GetString($bytes, 2, $bytes.Length - 2)
  }
  elseif ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF) {
    $text = [System.Text.Encoding]::BigEndianUnicode.GetString($bytes, 2, $bytes.Length - 2)
  }
  elseif ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
    $text = [System.Text.Encoding]::UTF8.GetString($bytes, 3, $bytes.Length - 3)
  }
  elseif ($bytes.Length -ge 2 -and $bytes[0] -ne 0 -and $bytes[1] -eq 0) {
    # UTF-16 LE without BOM: every ASCII character is followed by a zero byte
    $text = [System.Text.Encoding]::Unicode.GetString($bytes)
  }
  else {
    $text = [System.Text.Encoding]::UTF8.GetString($bytes)
  }
  return , [string[]]@($text -split "`r?`n" | Where-Object { $_ -ne '' })
}

# Runs 'auditpol /backup' into a temporary CSV file of the protected temporary folder and returns its lines. The file
# is removed afterwards. Throws on failure
function Get-AuditPolicyBackupLines {
  $csvPath = New-WinEnsTempFilePath -Extension '.csv'
  try {
    $output = & auditpol.exe /backup "/file:$csvPath" 2>&1
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0 -or -not (Test-Path -LiteralPath $csvPath)) {
      throw "auditpol /backup ha terminado con el código $exitCode. $($output -join ' ')"
    }
    $lines = Read-AuditPolicyBackupFile -Path $csvPath
    return , $lines
  }
  finally {
    Remove-WinEnsTempFiles -Paths $csvPath
  }
}

# Splits a line of a CSV file into its fields. Quoted fields may contain commas and doubled quotes
function Split-AuditPolicyCsvLine {
  param(
    [Parameter()]
    [AllowNull()]
    [AllowEmptyString()]
    [string]$Line
  )
  $fields = New-Object System.Collections.Generic.List[string]
  if ($null -eq $Line) { return , $fields.ToArray() }
  $current = New-Object System.Text.StringBuilder
  $inQuotes = $false
  for ($i = 0; $i -lt $Line.Length; $i++) {
    $char = $Line[$i]
    if ($inQuotes) {
      if ($char -eq '"') {
        if ($i + 1 -lt $Line.Length -and $Line[$i + 1] -eq '"') {
          [void]$current.Append('"')
          $i++
        }
        else {
          $inQuotes = $false
        }
      }
      else {
        [void]$current.Append($char)
      }
    }
    elseif ($char -eq '"') { $inQuotes = $true }
    elseif ($char -eq ',') {
      $fields.Add($current.ToString())
      [void]$current.Clear()
    }
    else { [void]$current.Append($char) }
  }
  $fields.Add($current.ToString())
  return , $fields.ToArray()
}

# Parses the lines of 'auditpol /backup'. The columns are read by position, because the header and the texts of the
# inclusion setting are localised: 0 Machine Name, 1 Policy Target, 2 Subcategory, 3 Subcategory GUID, 4 Inclusion
# Setting, 5 Exclusion Setting, 6 Setting Value (0 none, 1 success, 2 failure, 3 both). A line with more fields (an
# unquoted comma in a localised name) is read from the end: GUID fourth from the end, Setting Value last. Only lines
# whose GUID column holds a GUID are kept, which leaves out the header, the options (Option:...) and the global SACLs.
# Returns @{ Settings = hashtable (GUID in upper case -> number 0..3, or $null when the value is not a valid number);
# Duplicates = GUIDs found in more than one line (the first line is used) }
function ConvertFrom-AuditPolicyBackupLines {
  param(
    [Parameter()]
    [AllowNull()]
    [AllowEmptyCollection()]
    [string[]]$Lines
  )
  # PowerShell hashtables compare string keys case-insensitively; the keys are stored in upper case anyway
  $settings = @{}
  $duplicates = New-Object System.Collections.Generic.List[string]
  foreach ($line in @($Lines)) {
    if (-not $line) { continue }
    $fields = Split-AuditPolicyCsvLine -Line $line
    if ($fields.Count -lt 7) { continue }
    $guid = $fields[$fields.Count - 4].Trim()
    if (-not (Test-AuditSubcategoryGuid $guid)) { continue }
    # Per-user policies (not validated on a real machine): their target is an account (SID or DOMAIN\user), while the
    # system policy has the localised word 'System'. Only the system policy is checked
    $target = $fields[1].Trim()
    if ($target -match '\AS-1-\d' -or $target.Contains('\')) { continue }
    $key = $guid.ToUpperInvariant()
    if ($settings.ContainsKey($key)) {
      if (-not $duplicates.Contains($key)) { $duplicates.Add($key) }
      continue
    }
    $number = ConvertTo-PolicyNumber ($fields[$fields.Count - 1].Trim())
    if ($null -ne $number -and $number -ge 0 -and $number -le 3) { $settings[$key] = [int]$number }
    else { $settings[$key] = $null }
  }
  return [PSCustomObject]@{
    Settings   = $settings
    Duplicates = [string[]]$duplicates.ToArray()
  }
}

# Reads the setting of a subcategory from the cached audit policy (reading it with auditpol the first time). Returns
# @{ Found; Value (number 0..3, or $null if the line has no valid value); Duplicate }. Throws if auditpol fails or if
# its file holds no subcategory at all: a format that is not understood must never look like a subcategory that does
# not exist on this computer
function Get-AuditSubcategoryState {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Guid
  )
  if ($null -eq $script:AuditPolicyLines) {
    # Assigned first: Get-AuditPolicyBackupLines returns its list with the comma operator
    $lines = Get-AuditPolicyBackupLines
    $script:AuditPolicyLines = [string[]]@($lines)
  }
  $parsed = ConvertFrom-AuditPolicyBackupLines -Lines $script:AuditPolicyLines
  if ($parsed.Settings.Count -eq 0) {
    throw 'La copia de la política de auditoría obtenida con auditpol no contiene ninguna subcategoría: no se reconoce su formato.'
  }
  $key = $Guid.ToUpperInvariant()
  if (-not $parsed.Settings.ContainsKey($key)) {
    return [PSCustomObject]@{ Found = $false; Value = $null; Duplicate = $false }
  }
  return [PSCustomObject]@{
    Found     = $true
    Value     = $parsed.Settings[$key]
    Duplicate = ($parsed.Duplicates -contains $key)
  }
}

# Sets the success and failure auditing of a subcategory with 'auditpol /set'. The cached audit policy is cleared
# afterwards, also after a failure (part of the change may have been applied). Throws on failure
function Set-AuditSubcategorySetting {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Guid,
    [Parameter(Mandatory = $true)]
    [bool]$Success,
    [Parameter(Mandatory = $true)]
    [bool]$Failure
  )
  if (-not (Test-AuditSubcategoryGuid $Guid)) {
    throw "El GUID de la subcategoría de auditoría no es válido: '$Guid'."
  }
  $successArgument = if ($Success) { '/success:enable' } else { '/success:disable' }
  $failureArgument = if ($Failure) { '/failure:enable' } else { '/failure:disable' }
  try {
    $output = & auditpol.exe /set "/subcategory:$Guid" $successArgument $failureArgument 2>&1
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0) {
      throw "auditpol /set ha terminado con el código $exitCode. $($output -join ' ')"
    }
  }
  finally {
    $script:AuditPolicyLines = $null
  }
}

# Writes a setting (number 0..3) to a subcategory
function Set-AuditSubcategoryNumber {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Guid,
    [Parameter(Mandatory = $true)]
    [int]$Number
  )
  if ($Number -lt 0 -or $Number -gt 3) { throw "Valor de auditoría no válido: '$Number'." }
  Set-AuditSubcategorySetting -Guid $Guid -Success ([bool]($Number -band 1)) -Failure ([bool]($Number -band 2))
}

# Builds the backup entry (format 3) of a subcategory from the state read by Initialize
function New-AuditSubcategoryBackupEntry {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )
  $number = ConvertTo-AuditSettingNumber (Get-PropertyValue $PolicyMeta 'RawCurrentValue')
  if ($null -eq $number) {
    throw 'No se ha leído el valor actual de la subcategoría de auditoría, por lo que no se puede guardar en la copia de respaldo.'
  }
  return [ordered]@{
    WinEnsBackupEntry = 3
    Exists            = $true
    Value             = [int]$number
    SubcategoryGuid   = "$($PolicyMeta.SubcategoryGuid)"
  }
}

# Reads the backup entry of a subcategory: @{ WinEnsBackupEntry = 3; Exists = $true; Value = 0..3; SubcategoryGuid }.
# Returns @{ Value (number); Guid } or throws if the entry is not valid
function ConvertFrom-AuditSubcategoryBackupEntry {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Entry
  )
  $isEntry = ($Entry -is [System.Collections.IDictionary] -or $Entry -is [PSCustomObject]) -and "$(Get-PropertyValue $Entry 'WinEnsBackupEntry')" -eq '3'
  if (-not $isEntry) { throw 'La copia de respaldo no tiene el formato de una subcategoría de auditoría.' }
  if ((Get-PropertyValue $Entry 'Exists') -ne $true) { throw 'La copia de respaldo no contiene el valor de la subcategoría de auditoría.' }
  $guid = Get-PropertyValue $Entry 'SubcategoryGuid'
  if (-not (Test-AuditSubcategoryGuid $guid)) { throw "La copia de respaldo contiene un GUID de subcategoría no válido: '$guid'." }
  $value = Get-PropertyValue $Entry 'Value'
  # Only a number: a name would be a value written by hand
  $number = ConvertTo-PolicyNumber $value
  if ($null -eq $number -or $number -lt 0 -or $number -gt 3) {
    throw "La copia de respaldo contiene un valor de auditoría no válido: '$value'."
  }
  return [PSCustomObject]@{ Value = [int]$number; Guid = "$guid" }
}

# Reason reported when the subcategory of a policy changed since its backup was taken
function Get-AuditSubcategoryDefinitionChangedReason {
  return 'La definición de la política ha cambiado desde la copia de respaldo (subcategoría de auditoría distinta), por lo que no se restaurará automáticamente. Revisa el valor original en la copia y restáuralo manualmente si es necesario.'
}

# Reason reported when the subcategory of the backup does not exist on this computer any more
function Get-AuditSubcategoryMissingReason {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Guid
  )
  return "El sistema no tiene la subcategoría de auditoría $Guid, por lo que no se puede restaurar su valor."
}

# Handles the execution of advanced audit policy subcategories
function Invoke-AuditSubcategoryPolicy {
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

  if (-not $PolicyMeta.Initialized -and $Action -ne "Initialize") {
    Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no ha sido inicializada, por lo que no se ejecutará la acción." -NoConsole
    return
  }

  $prefix = "[$GroupName] [$($PolicyInfo.Name)]"
  $guid = "$(Get-PropertyValue $PolicyMeta 'SubcategoryGuid')"
  $missingReason = "El sistema no tiene la subcategoría de auditoría $guid"

  switch ($Action) {
    "Initialize" {
      if (-not (Test-AuditSubcategoryGuid $guid)) {
        Exit-WithError "$prefix El GUID de la subcategoría de auditoría no es válido: '$guid'."
        return
      }
      $expected = ConvertTo-AuditSettingNumber (Get-PropertyValue $PolicyMeta 'ExpectedValue')
      if ($null -eq $expected) {
        Exit-WithError "$prefix El valor esperado '$(Get-PropertyValue $PolicyMeta 'ExpectedValue')' no es válido: debe ser $((Get-AuditSettingNames) -join ', ')."
        return
      }
      try {
        $state = Get-AuditSubcategoryState -Guid $guid
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Exit-WithError "$prefix No se ha podido leer la política de auditoría del sistema: $_"
        return
      }

      $PolicyMeta.IsValid = $false
      $PolicyMeta.CurrentValue = $null
      $PolicyMeta | Add-Member -NotePropertyName RawCurrentValue -NotePropertyValue $null -Force
      $notApplicable = Get-PropertyValue $PolicyMeta 'NotApplicable'
      if (-not $state.Found) {
        # A subcategory that this version of Windows does not have. Another reason (AppliesTo...) is kept
        if (-not $notApplicable) {
          $PolicyMeta | Add-Member -NotePropertyName NotApplicable -NotePropertyValue $missingReason -Force
        }
        Show-Info -Message "$prefix $missingReason." -NoConsole
        $PolicyMeta.Initialized = $true
        return
      }
      # The subcategory exists now (a previous read may have marked it as missing)
      if ("$notApplicable" -eq $missingReason) {
        $PolicyMeta | Add-Member -NotePropertyName NotApplicable -NotePropertyValue $null -Force
      }
      if ($state.Duplicate) {
        Show-Warning -Message "$prefix La copia de auditpol contiene la subcategoría $guid más de una vez: se utiliza la primera." -NoConsole
      }
      if ($null -eq $state.Value) {
        Exit-WithError "$prefix La copia de auditpol no contiene un valor válido para la subcategoría $guid."
        return
      }
      $PolicyMeta.RawCurrentValue = [int]$state.Value
      $PolicyMeta.CurrentValue = ConvertTo-AuditSettingName $state.Value
      $PolicyMeta.IsValid = ([int]$state.Value -eq [int]$expected)
      $PolicyMeta.Initialized = $true
    }
    "Test" {
      Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue (Get-AuditSettingLabel (Get-PropertyValue $PolicyMeta 'ExpectedValue')) -CurrentValue (Get-AuditSettingLabel $PolicyMeta.CurrentValue) -ValidValue:$PolicyMeta.IsValid -PolicyMeta $PolicyMeta
    }
    "Backup" {
      Show-Info -Message "$prefix Creando copia de respaldo..." -NoConsole
      try {
        $entry = New-AuditSubcategoryBackupEntry -PolicyMeta $PolicyMeta
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Exit-WithError "$prefix $_"
        return
      }
      $Backup[$PolicyInfo.Name] = $entry
      Save-Backup -GroupName $GroupName -PolicyName $PolicyInfo.Name
    }
    "Set" {
      if ($PolicyMeta.IsValid) {
        Show-Info -Message "$prefix La política ya cumplía con el perfil."
      }
      elseif ($null -eq (Get-PropertyValue $PolicyMeta 'RawCurrentValue')) {
        # The planner does not apply policies without effect on this computer: nothing to write
        Show-Info -Message "$prefix $missingReason, por lo que no se ajustará." -NoConsole
      }
      else {
        Show-Info -Message "$prefix Ajustando política..." -NoConsole
        try {
          $expected = ConvertTo-AuditSettingNumber (Get-PropertyValue $PolicyMeta 'ExpectedValue')
          if ($null -eq $expected) { throw "El valor esperado '$(Get-PropertyValue $PolicyMeta 'ExpectedValue')' no es válido." }
          Set-AuditSubcategoryNumber -Guid $guid -Number $expected
          Show-Success "$prefix Política ajustada correctamente."
        }
        catch {
          if (Test-WinEnsExit $_) { throw }
          Exit-WithError "$prefix No se ha podido ajustar la política: $_"
          return
        }
      }
    }
    "Restore" {
      try {
        $entry = ConvertFrom-AuditSubcategoryBackupEntry -Entry $Backup[$PolicyInfo.Name]
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Exit-WithError "$prefix No se ha podido restaurar la copia de respaldo: $_"
        return
      }
      if ($entry.Guid -ine $guid) {
        $reason = Get-AuditSubcategoryDefinitionChangedReason
        Show-Warning -Message "$prefix $reason"
        Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason $reason
        return
      }
      $current = Get-PropertyValue $PolicyMeta 'RawCurrentValue'
      if ($null -eq $current) {
        $reason = Get-AuditSubcategoryMissingReason -Guid $guid
        Show-Warning -Message "$prefix $reason"
        Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason $reason
        return
      }
      if ([int]$current -eq $entry.Value) {
        Show-Info -Message "$prefix La política ya tenía el valor original. No se realizará ninguna acción."
        return
      }
      Show-Info -Message "$prefix Restaurando copia de respaldo..." -NoConsole
      try {
        Register-AppliedChange
        Set-AuditSubcategoryNumber -Guid $guid -Number $entry.Value
        Show-Success "$prefix Copia de respaldo restaurada."
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Exit-WithError "$prefix No se ha podido restaurar la copia de respaldo: $_"
        return
      }
    }
    "RestorePending" {
      try {
        $entry = ConvertFrom-AuditSubcategoryBackupEntry -Entry $Backup[$PolicyInfo.Name]
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        # The restore reports the error
        Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $true
        return
      }
      if ($entry.Guid -ine $guid) {
        $reason = Get-AuditSubcategoryDefinitionChangedReason
        Show-Warning -Message "$prefix $reason"
        Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $true -Unavailable -Reason $reason
        return
      }
      $current = Get-PropertyValue $PolicyMeta 'RawCurrentValue'
      if ($null -eq $current) {
        $reason = Get-AuditSubcategoryMissingReason -Guid $guid
        Show-Warning -Message "$prefix $reason"
        Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $true -Unavailable -Reason $reason
        return
      }
      Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending ([int]$current -ne $entry.Value)
    }
    "Assert" {
      Invoke-AuditSubcategoryPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Initialize"
      switch (Get-PropertyValue $script:Info 'Action') {
        "Set" {
          if (-not $PolicyMeta.IsValid -and $null -ne (Get-PropertyValue $PolicyMeta 'RawCurrentValue')) {
            $script:AnyPolicyNotValidated = $true
            Show-Warning -Message "$prefix La política se encuentra desajustada. Reintentando..."
            Invoke-AuditSubcategoryPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Set"
          }
        }
        "Restore" {
          # An entry that is not valid, that was taken for another subcategory or whose subcategory no longer exists was
          # already reported by the restore: retrying would not help
          try {
            $entry = ConvertFrom-AuditSubcategoryBackupEntry -Entry $Backup[$PolicyInfo.Name]
          }
          catch {
            if (Test-WinEnsExit $_) { throw }
            return
          }
          if ($entry.Guid -ine $guid) { return }
          $current = Get-PropertyValue $PolicyMeta 'RawCurrentValue'
          if ($null -eq $current) { return }
          if ([int]$current -ne $entry.Value) {
            $script:AnyPolicyNotValidated = $true
            Show-Warning -Message "$prefix La política no tiene el valor original. Reintentando..."
            Invoke-AuditSubcategoryPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Restore"
          }
        }
      }
    }
    Default {
      Exit-WithError "$prefix Acción '$($Action)' no soportada."
      return
    }
  }
}
