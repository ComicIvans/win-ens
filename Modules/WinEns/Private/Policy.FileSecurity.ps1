###############################################################################
# Policy.FileSecurity.ps1
# Execution of file and folder permission policies (type FileSecurity): the
# DACL of a system file or folder, applied with secedit through a [File
# Security] template, as the security guide does
#
# NOT validated on a real machine (only with mocks):
# - whether secedit applies the owner and group (O:/G:) written in the SDDL of a
#   [File Security] line (Restore checks the owner afterwards and fixes it with
#   icacls);
# - whether icacls /setowner can give the object back to TrustedInstaller
#   without extra privileges, once the DACL has been restored (it needs
#   SeRestorePrivilege when the administrators no longer have full control);
# - whether Windows keeps the inheritance flags (OI/CI) of the guide's SDDL on a
#   file (the comparison ignores them on files, so either result complies);
# - restoring an unprotected DACL: its inherited ACEs are removed from the SDDL
#   written back, so that Windows inherits them again from the parent folder;
# - Mode 0 propagates the inheritable permissions of a folder to its children,
#   and the permissions of the children are not part of the backup.
###############################################################################

# Template for FileSecurityPolicyMeta (Invoke-Group finds it by name with Get-Variable, like the ones in
# Templates.ps1). Mode is the mode column of the template (0, 1 or 2)
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$FileSecurityPolicyMetaTemplate = [PSCustomObject]@{
  Name             = ''
  Description      = ''
  Type             = 'FileSecurity'
  Path             = ''
  Mode             = 0
  ExpectedValue    = ''
  ComparisonMethod = ''
}

# Maps the generic rights of an access mask (GENERIC_READ, GENERIC_WRITE, GENERIC_EXECUTE, GENERIC_ALL) to the
# specific rights of files and folders (FILE_GENERIC_READ...), so that 'GA' and 'FA' compare equal. The mask of an ACE
# is a signed Int32 (GENERIC_READ is its sign bit): it is handled as an unsigned value in a 64-bit integer. The
# constants are decimal because hexadecimal literals such as 0x80000000 are negative Int32 values in PowerShell
function ConvertTo-FileSpecificAccessMask {
  param(
    [Parameter(Mandatory = $true)]
    [long]$Mask
  )
  $value = $Mask
  if ($value -lt 0) { $value += 4294967296 }
  # Clear the four generic bits (0xF0000000)
  $specific = $value -band (-bnot [long]4026531840)
  # GENERIC_READ (0x80000000) -> FILE_GENERIC_READ (0x120089)
  if ($value -band [long]2147483648) { $specific = $specific -bor [long]1179785 }
  # GENERIC_WRITE (0x40000000) -> FILE_GENERIC_WRITE (0x120116)
  if ($value -band [long]1073741824) { $specific = $specific -bor [long]1179926 }
  # GENERIC_EXECUTE (0x20000000) -> FILE_GENERIC_EXECUTE (0x1200A0)
  if ($value -band [long]536870912) { $specific = $specific -bor [long]1179808 }
  # GENERIC_ALL (0x10000000) -> FILE_ALL_ACCESS (0x1F01FF)
  if ($value -band [long]268435456) { $specific = $specific -bor [long]2032127 }
  return [long]$specific
}

# Parses an SDDL string into a RawSecurityDescriptor. Throws a clear error if it is not valid
function ConvertTo-FileSecurityDescriptor {
  param(
    [Parameter()]
    [AllowNull()]
    [AllowEmptyString()]
    [string]$Sddl
  )
  if (-not $Sddl -or -not $Sddl.Trim()) { throw 'Descriptor de seguridad vacío.' }
  try {
    return (New-Object System.Security.AccessControl.RawSecurityDescriptor($Sddl.Trim()))
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    throw "Descriptor de seguridad (SDDL) no válido: '$Sddl'."
  }
}

# Normalises the DACL of an SDDL string into facts that do not depend on how it is written:
#   Protected  the DACL does not inherit from the parent folder (flag P)
#   NullDacl   there is no DACL (no D: part, or D:NO_ACCESS_CONTROL)
#   Facts      sorted list of 'type|SID|scope|0xMASK', one per ACE type, SID and scope, with the masks of the same key
#              merged and the generic rights mapped to file rights. Scopes: 'Self' (the ACE applies to the object:
#              it is not inherit-only) and, for folders only, 'Inherit:<OI><CI><NP>' (what the children inherit)
# This makes the comparison independent of the order of the ACEs, of 'FA' against '0x1f01ff' or 'GA', and of the way
# Windows splits an inheritable ACE with generic rights on a folder ((A;;FA;;;SY) + (A;OICIIO;GA;;;SY) is the same
# as (A;OICI;FA;;;SY)). On a file the inheritance flags have no effect and are ignored. Inherited ACEs (ID) are
# ignored: a protected DACL has none, and in an unprotected DACL they come from the parent folder, not from the
# policy. ACEs other than the common allow/deny ones are compared by their binary form
function Get-FileSecurityDaclFacts {
  param(
    [Parameter()]
    [AllowNull()]
    [AllowEmptyString()]
    [string]$Sddl,
    [Parameter()]
    [bool]$IsContainer = $false
  )
  $descriptor = ConvertTo-FileSecurityDescriptor -Sddl $Sddl
  $protected = [bool]($descriptor.ControlFlags -band [System.Security.AccessControl.ControlFlags]::DiscretionaryAclProtected)
  $dacl = $descriptor.DiscretionaryAcl
  if ($null -eq $dacl) {
    return [PSCustomObject]@{ Protected = $protected; NullDacl = $true; Facts = [string[]]@() }
  }

  $inherited = [int][System.Security.AccessControl.AceFlags]::Inherited
  $inheritOnly = [int][System.Security.AccessControl.AceFlags]::InheritOnly
  $objectInherit = [int][System.Security.AccessControl.AceFlags]::ObjectInherit
  $containerInherit = [int][System.Security.AccessControl.AceFlags]::ContainerInherit
  $noPropagate = [int][System.Security.AccessControl.AceFlags]::NoPropagateInherit

  $masks = @{}
  foreach ($ace in $dacl) {
    $flags = [int]$ace.AceFlags
    if ($flags -band $inherited) { continue }
    if ($ace -isnot [System.Security.AccessControl.CommonAce] -or $ace.IsCallback) {
      $bytes = New-Object byte[] $ace.BinaryLength
      $ace.GetBinaryForm($bytes, 0)
      $masks["Other|$([System.Convert]::ToBase64String($bytes))"] = [long]0
      continue
    }
    $prefix = "$($ace.AceQualifier)|$($ace.SecurityIdentifier.Value)"
    $mask = ConvertTo-FileSpecificAccessMask -Mask $ace.AccessMask
    $keys = New-Object System.Collections.Generic.List[string]
    if (-not ($flags -band $inheritOnly)) { $keys.Add("$prefix|Self") }
    if ($IsContainer -and ($flags -band ($objectInherit -bor $containerInherit))) {
      $scope = 'Inherit:'
      if ($flags -band $objectInherit) { $scope += 'OI' }
      if ($flags -band $containerInherit) { $scope += 'CI' }
      if ($flags -band $noPropagate) { $scope += 'NP' }
      $keys.Add("$prefix|$scope")
    }
    foreach ($key in $keys) {
      if ($masks.ContainsKey($key)) { $masks[$key] = $masks[$key] -bor $mask } else { $masks[$key] = $mask }
    }
  }

  [string[]]$facts = @(foreach ($key in $masks.Keys) { '{0}|0x{1:X}' -f $key, $masks[$key] })
  [System.Array]::Sort($facts, [System.StringComparer]::OrdinalIgnoreCase)
  return [PSCustomObject]@{ Protected = $protected; NullDacl = $false; Facts = $facts }
}

# True if two SDDL strings have the same DACL for an object (see Get-FileSecurityDaclFacts): same protection flag and
# the same effective and inheritable permissions. Owner, group and the other control flags (AI, AR) are not compared.
# Throws if either SDDL is not valid
function Test-FileSecurityDaclMatch {
  param(
    [Parameter()]
    [AllowNull()]
    [AllowEmptyString()]
    [string]$Current,
    [Parameter()]
    [AllowNull()]
    [AllowEmptyString()]
    [string]$Expected,
    [Parameter()]
    [bool]$IsContainer = $false
  )
  $currentFacts = Get-FileSecurityDaclFacts -Sddl $Current -IsContainer $IsContainer
  $expectedFacts = Get-FileSecurityDaclFacts -Sddl $Expected -IsContainer $IsContainer
  if ($currentFacts.Protected -ne $expectedFacts.Protected) { return $false }
  if ($currentFacts.NullDacl -ne $expectedFacts.NullDacl) { return $false }
  if ($currentFacts.Facts.Count -ne $expectedFacts.Facts.Count) { return $false }
  for ($i = 0; $i -lt $currentFacts.Facts.Count; $i++) {
    if (-not [string]::Equals($currentFacts.Facts[$i], $expectedFacts.Facts[$i], [System.StringComparison]::OrdinalIgnoreCase)) { return $false }
  }
  return $true
}

# Owner SID of an SDDL string ('S-1-5-...'), or $null if it has none
function Get-FileSecurityOwner {
  param(
    [Parameter()]
    [AllowNull()]
    [AllowEmptyString()]
    [string]$Sddl
  )
  $descriptor = ConvertTo-FileSecurityDescriptor -Sddl $Sddl
  if ($null -eq $descriptor.Owner) { return $null }
  return $descriptor.Owner.Value
}

# DACL part ('D:...') of an SDDL string
function ConvertTo-FileSecurityDaclSddl {
  param(
    [Parameter()]
    [AllowNull()]
    [AllowEmptyString()]
    [string]$Sddl
  )
  $descriptor = ConvertTo-FileSecurityDescriptor -Sddl $Sddl
  return $descriptor.GetSddlForm([System.Security.AccessControl.AccessControlSections]::Access)
}

# Reads the security descriptor of a file or folder (owner, group and DACL, not the SACL) and returns it as SDDL.
# Throws if it cannot be read
function Get-FileSecurityDescriptor {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path
  )
  $acl = Get-Acl -LiteralPath $Path -ErrorAction Stop
  if ($null -eq $acl) { throw "No se ha podido leer el descriptor de seguridad de '$Path'." }
  $sddl = "$($acl.Sddl)"
  if (-not $sddl) { throw "El descriptor de seguridad de '$Path' está vacío." }
  $descriptor = ConvertTo-FileSecurityDescriptor -Sddl $sddl
  return $descriptor.GetSddlForm([System.Security.AccessControl.AccessControlSections]'Owner, Group, Access')
}

# True if a text can be written between double quotes in a line of a security template: values come from policies or
# from backup files, so quotes and control characters (line breaks) are rejected, as they could inject other lines
function Test-FileSecurityTemplateText {
  param(
    [Parameter()]
    [AllowNull()]
    [AllowEmptyString()]
    [string]$Text
  )
  if (-not $Text) { return $false }
  return ($Text.Length -le 8192 -and $Text -notmatch '[\x00-\x1F\x7F"]')
}

# Re-writes an SDDL string through RawSecurityDescriptor (owner, group and DACL; never the SACL), so that only a
# well-formed descriptor reaches the template. Throws if it is not valid or has no DACL
function ConvertTo-FileSecurityTemplateSddl {
  param(
    [Parameter()]
    [AllowNull()]
    [AllowEmptyString()]
    [string]$Sddl
  )
  $descriptor = ConvertTo-FileSecurityDescriptor -Sddl $Sddl
  if (-not ($descriptor.ControlFlags -band [System.Security.AccessControl.ControlFlags]::DiscretionaryAclPresent)) {
    throw "El descriptor de seguridad no contiene una DACL: '$Sddl'."
  }
  $sections = [System.Security.AccessControl.AccessControlSections]::Access
  if ($null -ne $descriptor.Owner) { $sections = $sections -bor [System.Security.AccessControl.AccessControlSections]::Owner }
  if ($null -ne $descriptor.Group) { $sections = $sections -bor [System.Security.AccessControl.AccessControlSections]::Group }
  $text = $descriptor.GetSddlForm($sections)
  if (-not (Test-FileSecurityTemplateText $text)) {
    throw "El descriptor de seguridad contiene caracteres no permitidos en una plantilla de seguridad."
  }
  return $text
}

# Applies the security descriptor of one file or folder with secedit, through a minimal template with a [File
# Security] section and a temporary database (the same safe temporary files as Invoke-SecurityTemplate: the template
# stays open, read only, while secedit runs, and every temporary file is removed afterwards). Mode is the mode column
# of the template (0: configure and propagate the inheritable permissions to the children; 1: do not allow
# replacing the permissions; 2: replace the permissions of the children). Throws if the values are not valid or if
# secedit ends with an error code (the caller reads the descriptor again: secedit can end with a non-zero code when it
# only reports warnings)
function Invoke-FileSecurityTemplate {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path,
    [Parameter(Mandatory = $true)]
    [AllowNull()]
    [object]$Mode,
    [Parameter(Mandatory = $true)]
    [string]$Sddl
  )

  if (-not (Test-FileSecurityTemplateText $Path) -or -not [System.IO.Path]::IsPathRooted($Path)) {
    throw "Ruta no válida para una plantilla de seguridad: '$Path'."
  }
  $modeNumber = ConvertTo-PolicyNumber $Mode
  if ($null -eq $modeNumber -or $modeNumber -lt 0 -or $modeNumber -gt 2) {
    throw "Modo no válido para una plantilla de seguridad de archivos: '$Mode' (se esperaba 0, 1 o 2)."
  }
  $templateSddl = ConvertTo-FileSecurityTemplateSddl -Sddl $Sddl

  $lines = @(
    '[Unicode]'
    'Unicode=yes'
    '[Version]'
    'signature="$CHICAGO$"'
    'Revision=1'
    '[File Security]'
    ('"{0}",{1},"{2}"' -f $Path, $modeNumber, $templateSddl)
  )

  $cfgPath = New-WinEnsTempFilePath -Extension '.inf'
  $dbPath = New-WinEnsTempFilePath -Extension '.sdb'
  $logPath = New-WinEnsTempFilePath -Extension '.log'
  $template = $null
  $failure = $null
  try {
    # The template stays open (read only, shared for reading) until secedit has applied it
    $template = Open-SecurityTemplateFile -Path $cfgPath -Lines $lines
    $output = & secedit.exe /configure /db $dbPath /cfg $cfgPath /areas FILESTORE /log $logPath /quiet 2>&1
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0) {
      $detail = if (Test-Path -LiteralPath $logPath) { (Get-Content -LiteralPath $logPath -Tail 15 -ErrorAction SilentlyContinue) -join ' ' } else { $output -join ' ' }
      $failure = "secedit /configure ha terminado con el código $exitCode. $detail"
    }
  }
  finally {
    if ($template) { $template.Dispose() }
    Remove-WinEnsTempFiles -Paths @($cfgPath, $dbPath, $logPath)
  }
  if ($failure) { throw $failure }
}

# Sets the owner of a file or folder (only the object itself, not its children) with icacls. Throws if the values are
# not valid or icacls fails. NOT validated on a real machine: giving the object back to TrustedInstaller may need
# SeRestorePrivilege
function Set-FileSecurityOwner {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path,
    [Parameter(Mandatory = $true)]
    [string]$Sid
  )
  if (-not (Test-FileSecurityTemplateText $Path) -or -not [System.IO.Path]::IsPathRooted($Path)) {
    throw "Ruta no válida: '$Path'."
  }
  if ($Sid -notmatch '^S-1-\d+(-\d+)+$') { throw "Identificador de seguridad (SID) no válido: '$Sid'." }
  $output = & icacls.exe $Path /setowner "*$Sid" /Q 2>&1
  if ($LASTEXITCODE -ne 0) {
    throw "icacls /setowner ha terminado con el código $LASTEXITCODE. $($output -join ' ')"
  }
}

# Path of the policy with its environment variables expanded (%SystemRoot%...)
function Get-FileSecurityExpandedPath {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )
  $path = "$(Get-PropertyValue $PolicyMeta 'Path')".Trim()
  if (-not $path) { throw 'La política no define la ruta del archivo o la carpeta.' }
  return [System.Environment]::ExpandEnvironmentVariables($path).Trim()
}

# Path normalised to compare two spellings of the same object (case-insensitive)
function ConvertTo-NormalizedFileSecurityPath {
  param(
    [Parameter()]
    [AllowNull()]
    [string]$Path
  )
  if (-not $Path) { return '' }
  return (($Path.Trim() -replace '/', '\').TrimEnd('\'))
}

# Reads the current state of the object of a policy and sets its runtime properties:
#   ExpandedPath     path with the environment variables expanded
#   ObjectMissing    the file or folder does not exist (the policy is not applicable: NotApplicable = 'No existe <path>')
#   IsContainer      the object is a folder
#   CurrentValue     DACL part of the descriptor ('D:...'), or 'No existe'
#   RawCurrentValue  full descriptor ('O:..G:..D:..'), or $null
#   CurrentOwner     owner SID, or $null
#   IsValid          the DACL matches the expected one (a missing object is not changed and counts as valid)
# Throws if the descriptor cannot be read or the expected SDDL is not valid
function Update-FileSecurityState {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )
  $path = Get-FileSecurityExpandedPath -PolicyMeta $PolicyMeta
  $PolicyMeta | Add-Member -NotePropertyName ExpandedPath -NotePropertyValue $path -Force
  $missingReason = "No existe $path"
  $notApplicable = Get-PropertyValue $PolicyMeta 'NotApplicable'

  if (-not (Test-Path -LiteralPath $path)) {
    $PolicyMeta.CurrentValue = 'No existe'
    $PolicyMeta.IsValid = $true
    $PolicyMeta | Add-Member -NotePropertyName ObjectMissing -NotePropertyValue $true -Force
    $PolicyMeta | Add-Member -NotePropertyName IsContainer -NotePropertyValue $false -Force
    $PolicyMeta | Add-Member -NotePropertyName RawCurrentValue -NotePropertyValue $null -Force
    $PolicyMeta | Add-Member -NotePropertyName CurrentOwner -NotePropertyValue $null -Force
    # A reason set when the policy was loaded (AppliesTo, build) is kept
    if (-not $notApplicable) {
      $PolicyMeta | Add-Member -NotePropertyName NotApplicable -NotePropertyValue $missingReason -Force
    }
    return
  }

  # The object exists now: the reason set by a previous read is removed (never a reason set when it was loaded)
  if ((Get-PropertyValue $PolicyMeta 'ObjectMissing') -eq $true -and "$notApplicable" -eq $missingReason) {
    $PolicyMeta | Add-Member -NotePropertyName NotApplicable -NotePropertyValue $null -Force
  }
  $PolicyMeta | Add-Member -NotePropertyName ObjectMissing -NotePropertyValue $false -Force
  $isContainer = [bool](Test-Path -LiteralPath $path -PathType Container)
  $PolicyMeta | Add-Member -NotePropertyName IsContainer -NotePropertyValue $isContainer -Force

  $full = Get-FileSecurityDescriptor -Path $path
  $PolicyMeta.CurrentValue = ConvertTo-FileSecurityDaclSddl -Sddl $full
  $PolicyMeta | Add-Member -NotePropertyName RawCurrentValue -NotePropertyValue $full -Force
  $PolicyMeta | Add-Member -NotePropertyName CurrentOwner -NotePropertyValue (Get-FileSecurityOwner -Sddl $full) -Force
  $PolicyMeta.IsValid = $false
  $PolicyMeta.IsValid = [bool](Test-FileSecurityDaclMatch -Current $full -Expected "$(Get-PropertyValue $PolicyMeta 'ExpectedValue')" -IsContainer $isContainer)
}

# Builds the backup entry (format 3) of a file permission policy from the state read by Initialize:
# @{ WinEnsBackupEntry = 3; Path = <expanded path>; Exists = <bool>; Value = <full SDDL O:..G:..D:..> or $null }
function New-FileSecurityBackupEntry {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )
  $exists = (Get-PropertyValue $PolicyMeta 'ObjectMissing') -ne $true
  $value = if ($exists) { "$(Get-PropertyValue $PolicyMeta 'RawCurrentValue')" } else { $null }
  if ($exists -and -not $value) { throw 'No se ha leído el descriptor de seguridad actual, por lo que no se puede crear la copia de respaldo.' }
  return [ordered]@{
    WinEnsBackupEntry = 3
    Path              = "$(Get-PropertyValue $PolicyMeta 'ExpandedPath')"
    Exists            = $exists
    Value             = $value
  }
}

# Reads the backup entry of a file permission policy. Returns @{ Path; Exists; Value; Owner } or throws if the entry is
# not valid (the backup file could have been modified: the descriptor must be a well-formed SDDL with a DACL)
function ConvertFrom-FileSecurityBackupEntry {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Entry
  )
  $isEntry = ($Entry -is [System.Collections.IDictionary] -or $Entry -is [PSCustomObject]) -and "$(Get-PropertyValue $Entry 'WinEnsBackupEntry')" -eq '3'
  if (-not $isEntry) { throw 'La copia de respaldo no contiene una entrada válida para una política de permisos de archivos.' }
  $path = Get-PropertyValue $Entry 'Path'
  if ($path -isnot [string] -or -not $path.Trim()) { throw 'La copia de respaldo no indica la ruta del archivo o la carpeta.' }
  $exists = Get-PropertyValue $Entry 'Exists'
  if ($exists -isnot [bool]) { throw 'La copia de respaldo no indica si el archivo o la carpeta existía.' }
  $value = Get-PropertyValue $Entry 'Value'
  $owner = $null
  if ($exists) {
    if ($value -isnot [string] -or -not $value.Trim()) { throw 'La copia de respaldo indica que el objeto existía, pero no contiene su descriptor de seguridad.' }
    if (-not (Test-FileSecurityTemplateText $value)) { throw 'El descriptor de seguridad de la copia de respaldo contiene caracteres no permitidos.' }
    try {
      $descriptor = New-Object System.Security.AccessControl.RawSecurityDescriptor($value)
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      throw "La copia de respaldo contiene un descriptor de seguridad no válido: '$value'."
    }
    if (-not ($descriptor.ControlFlags -band [System.Security.AccessControl.ControlFlags]::DiscretionaryAclPresent)) {
      throw 'El descriptor de seguridad de la copia de respaldo no contiene una DACL.'
    }
    if ($null -ne $descriptor.Owner) { $owner = $descriptor.Owner.Value }
  }
  elseif ($null -ne $value) {
    throw 'La copia de respaldo indica que el objeto no existía, pero contiene un descriptor de seguridad.'
  }
  return [PSCustomObject]@{ Path = $path.Trim(); Exists = $exists; Value = $value; Owner = $owner }
}

# Reason reported when the path of the policy changed since its backup was taken
function Get-FileSecurityDefinitionChangedReason {
  param(
    [Parameter(Mandatory = $true)]
    [string]$BackupPath
  )
  return "La definición de la política ha cambiado desde la copia de respaldo (la copia se tomó de '$BackupPath'), por lo que no se restaurará automáticamente. Revisa el descriptor original en la copia y restáuralo manualmente si es necesario."
}

# Reason why the backup of a policy cannot be restored automatically, or $null: the path changed since the backup was
# taken, or the object existed then and does not exist now
function Get-FileSecurityRestoreBlocker {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$Entry
  )
  $currentPath = "$(Get-PropertyValue $PolicyMeta 'ExpandedPath')"
  if ((ConvertTo-NormalizedFileSecurityPath $Entry.Path) -ine (ConvertTo-NormalizedFileSecurityPath $currentPath)) {
    return (Get-FileSecurityDefinitionChangedReason -BackupPath $Entry.Path)
  }
  if ($Entry.Exists -and (Get-PropertyValue $PolicyMeta 'ObjectMissing') -eq $true) {
    return "No existe $currentPath, por lo que no se pueden restaurar sus permisos originales. Revisa el descriptor original en la copia de respaldo."
  }
  return $null
}

# True if the current state matches the backup entry: same owner, same protection flag and same explicit DACL. A backup
# taken when the object did not exist matches any state (there is nothing to restore)
function Test-FileSecurityRestoreMatch {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$Entry
  )
  if (-not $Entry.Exists) { return $true }
  if ((Get-PropertyValue $PolicyMeta 'ObjectMissing') -eq $true) { return $false }
  $raw = "$(Get-PropertyValue $PolicyMeta 'RawCurrentValue')"
  if (-not $raw) { return $false }
  if ($Entry.Owner -and "$(Get-PropertyValue $PolicyMeta 'CurrentOwner')" -ne $Entry.Owner) { return $false }
  return [bool](Test-FileSecurityDaclMatch -Current $raw -Expected $Entry.Value -IsContainer ([bool](Get-PropertyValue $PolicyMeta 'IsContainer')))
}

# SDDL written back by the restore: the saved descriptor (owner, group and DACL). When the saved DACL was not protected,
# its inherited ACEs are removed, so that they are not written as explicit ACEs and Windows inherits them again from
# the parent folder (NOT validated on a real machine)
function Get-FileSecurityRestoreSddl {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Sddl
  )
  $descriptor = ConvertTo-FileSecurityDescriptor -Sddl $Sddl
  $dacl = $descriptor.DiscretionaryAcl
  $protected = [bool]($descriptor.ControlFlags -band [System.Security.AccessControl.ControlFlags]::DiscretionaryAclProtected)
  if ($null -ne $dacl -and -not $protected) {
    $inherited = [int][System.Security.AccessControl.AceFlags]::Inherited
    $explicit = New-Object System.Security.AccessControl.RawAcl($dacl.Revision, $dacl.Count)
    $index = 0
    foreach ($ace in $dacl) {
      if ([int]$ace.AceFlags -band $inherited) { continue }
      $explicit.InsertAce($index, $ace)
      $index++
    }
    $descriptor.DiscretionaryAcl = $explicit
  }
  return (ConvertTo-FileSecurityTemplateSddl -Sddl ($descriptor.GetSddlForm([System.Security.AccessControl.AccessControlSections]'Owner, Group, Access')))
}

# Handles the execution of file and folder permission policies
function Invoke-FileSecurityPolicy {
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
  $missing = (Get-PropertyValue $PolicyMeta 'ObjectMissing') -eq $true

  switch ($Action) {
    "Initialize" {
      # Read the descriptor of the object; a missing object makes the policy not applicable
      try {
        Update-FileSecurityState -PolicyMeta $PolicyMeta
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Exit-WithError "$prefix No se han podido comprobar los permisos de '$(Get-PropertyValue $PolicyMeta 'Path')': $_"
        return
      }
      $PolicyMeta.Initialized = $true
    }
    "Test" {
      Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $PolicyMeta.ExpectedValue -CurrentValue $PolicyMeta.CurrentValue -ValidValue:$PolicyMeta.IsValid -PolicyMeta $PolicyMeta
    }
    "Backup" {
      Show-Info -Message "$prefix Creando copia de respaldo..." -NoConsole
      try {
        $Backup[$PolicyInfo.Name] = New-FileSecurityBackupEntry -PolicyMeta $PolicyMeta
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Exit-WithError "$prefix No se ha podido crear la copia de respaldo: $_"
        return
      }
      Save-Backup -GroupName $GroupName -PolicyName $PolicyInfo.Name
    }
    "Set" {
      if ($missing) {
        Show-Info -Message "$prefix No existe $($PolicyMeta.ExpandedPath): no se realizará ninguna acción."
        return
      }
      if ($PolicyMeta.IsValid) {
        Show-Info -Message "$prefix La política ya cumplía con el perfil."
        return
      }

      # Apply the DACL with secedit, then read the descriptor again to check it
      Show-Info -Message "$prefix Ajustando política..." -NoConsole
      $failure = $null
      try {
        Invoke-FileSecurityTemplate -Path $PolicyMeta.ExpandedPath -Mode (Get-PropertyValue $PolicyMeta 'Mode' -Default 0) -Sddl "$($PolicyMeta.ExpectedValue)"
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        $failure = "$_"
      }
      try {
        Update-FileSecurityState -PolicyMeta $PolicyMeta
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        $detail = if ($failure) { "$failure " } else { '' }
        Exit-WithError "$prefix No se ha podido ajustar la política: $($detail)No se han podido leer los permisos después de aplicarlos: $_"
        return
      }
      if ($PolicyMeta.IsValid) {
        if ($failure) {
          Show-Warning -Message "$prefix $failure Se ha comprobado que los permisos se han aplicado, por lo que se continúa." -NoConsole
        }
        Show-Success "$prefix Política ajustada correctamente."
      }
      elseif ($failure) {
        Exit-WithError "$prefix No se ha podido ajustar la política: $failure"
        return
      }
      else {
        # The validation loop (Assert) retries the policy and reports it if it still does not comply
        Show-Warning -Message "$prefix secedit ha terminado sin errores, pero los permisos de '$($PolicyMeta.ExpandedPath)' no coinciden todavía con los esperados."
      }
    }
    "Restore" {
      try {
        $entry = ConvertFrom-FileSecurityBackupEntry -Entry $Backup[$PolicyInfo.Name]
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Exit-WithError "$prefix No se ha podido restaurar la copia de respaldo: $_"
        return
      }
      $blocker = Get-FileSecurityRestoreBlocker -PolicyMeta $PolicyMeta -Entry $entry
      if ($blocker) {
        Show-Warning -Message "$prefix $blocker"
        Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason $blocker
        return
      }
      if (-not $entry.Exists) {
        Show-Info -Message "$prefix El objeto no existía cuando se creó la copia de respaldo. No se realizará ninguna acción."
        return
      }
      if (Test-FileSecurityRestoreMatch -PolicyMeta $PolicyMeta -Entry $entry) {
        Show-Info -Message "$prefix La política ya tenía el valor original. No se realizará ninguna acción."
        return
      }

      Show-Info -Message "$prefix Restaurando copia de respaldo..." -NoConsole
      Register-AppliedChange
      $failure = $null
      try {
        $restoreSddl = Get-FileSecurityRestoreSddl -Sddl $entry.Value
        Invoke-FileSecurityTemplate -Path $PolicyMeta.ExpandedPath -Mode (Get-PropertyValue $PolicyMeta 'Mode' -Default 0) -Sddl $restoreSddl
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        $failure = "$_"
      }
      try {
        Update-FileSecurityState -PolicyMeta $PolicyMeta
        # secedit may not apply the owner of the SDDL (not validated): it is set again with icacls
        if ($entry.Owner -and -not (Get-PropertyValue $PolicyMeta 'ObjectMissing') -and "$(Get-PropertyValue $PolicyMeta 'CurrentOwner')" -ne $entry.Owner) {
          Show-Info -Message "$prefix Restaurando el propietario original ($($entry.Owner))..." -NoConsole
          Set-FileSecurityOwner -Path $PolicyMeta.ExpandedPath -Sid $entry.Owner
          Update-FileSecurityState -PolicyMeta $PolicyMeta
        }
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        $detail = if ($failure) { "$failure " } else { '' }
        Exit-WithError "$prefix No se ha podido restaurar la copia de respaldo: $detail$_"
        return
      }
      if (Test-FileSecurityRestoreMatch -PolicyMeta $PolicyMeta -Entry $entry) {
        if ($failure) {
          Show-Warning -Message "$prefix $failure Se ha comprobado que los permisos originales se han restaurado, por lo que se continúa." -NoConsole
        }
        Show-Success "$prefix Copia de respaldo restaurada."
      }
      elseif ($failure) {
        Exit-WithError "$prefix No se ha podido restaurar la copia de respaldo: $failure"
        return
      }
      else {
        # The validation loop (Assert) retries the restore and reports it if it still does not match
        Show-Warning -Message "$prefix secedit ha terminado sin errores, pero los permisos de '$($PolicyMeta.ExpandedPath)' no coinciden todavía con los de la copia de respaldo."
      }
    }
    "RestorePending" {
      try {
        $entry = ConvertFrom-FileSecurityBackupEntry -Entry $Backup[$PolicyInfo.Name]
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        # The restore reports the error
        Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $true
        return
      }
      $blocker = Get-FileSecurityRestoreBlocker -PolicyMeta $PolicyMeta -Entry $entry
      if ($blocker) {
        Show-Warning -Message "$prefix $blocker"
        Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $true -Unavailable -Reason $blocker
        return
      }
      $isMatch = Test-FileSecurityRestoreMatch -PolicyMeta $PolicyMeta -Entry $entry
      Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending (-not $isMatch)
    }
    "Assert" {
      Invoke-FileSecurityPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Initialize"
      if ((Get-PropertyValue $PolicyMeta 'ObjectMissing') -eq $true -and (Get-PropertyValue $script:Info 'Action') -eq 'Set') { return }
      switch (Get-PropertyValue $script:Info 'Action') {
        "Set" {
          if (-not $PolicyMeta.IsValid) {
            $script:AnyPolicyNotValidated = $true
            Show-Warning -Message "$prefix La política se encuentra desajustada. Reintentando..."
            Invoke-FileSecurityPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Set"
          }
        }
        "Restore" {
          # An entry that is not valid, taken for another path or of an object that no longer exists was already
          # reported by the restore: retrying would not help
          try {
            $entry = ConvertFrom-FileSecurityBackupEntry -Entry $Backup[$PolicyInfo.Name]
          }
          catch {
            if (Test-WinEnsExit $_) { throw }
            return
          }
          if (Get-FileSecurityRestoreBlocker -PolicyMeta $PolicyMeta -Entry $entry) { return }
          if (-not (Test-FileSecurityRestoreMatch -PolicyMeta $PolicyMeta -Entry $entry)) {
            $script:AnyPolicyNotValidated = $true
            Show-Warning -Message "$prefix La política no tiene el valor original. Reintentando..."
            Invoke-FileSecurityPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Restore"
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
