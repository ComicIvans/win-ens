###############################################################################
# Secedit.ps1
# Temporary files and secedit helpers (export and single-setting templates)
###############################################################################

# Returns the folder for temporary files (created by Invoke-WinEns inside the tool's protected folder)
function Get-WinEnsTempFolder {
  $folder = if ($script:TempFolder) { $script:TempFolder } else { Join-Path (Get-WinEnsRoot) 'Temp' }
  if (-not (Test-Path -LiteralPath $folder)) {
    New-Item -Path $folder -ItemType Directory -Force | Out-Null
  }
  # A junction or symbolic link would send the exported policy and the templates to another folder
  $item = Get-Item -LiteralPath $folder -Force -ErrorAction Stop
  if ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
    throw "La carpeta temporal '$folder' es un enlace o una unión, por lo que no se utilizará."
  }
  return $folder
}

# Returns a new, unpredictable temporary file path
function New-WinEnsTempFilePath {
  param(
    [Parameter()]
    [string]$Extension = '.tmp'
  )
  return Join-Path (Get-WinEnsTempFolder) ("{0}{1}" -f [guid]::NewGuid().ToString('N'), $Extension)
}

# Removes the files created for a temporary path (secedit may create companion files with the same base name)
function Remove-WinEnsTempFiles {
  param(
    [Parameter(Mandatory = $true)]
    [string[]]$Paths
  )
  foreach ($path in $Paths) {
    if (-not $path) { continue }
    $folder = Split-Path -Path $path -Parent
    $baseName = [System.IO.Path]::GetFileNameWithoutExtension($path)
    Get-ChildItem -LiteralPath $folder -Filter "$baseName.*" -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
  }
}

# Exports the current local security policy with secedit and returns its lines. Throws on failure
function Export-SecurityPolicyLines {
  $cfgPath = New-WinEnsTempFilePath -Extension '.inf'
  try {
    $output = & secedit.exe /export /cfg $cfgPath /quiet 2>&1
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $cfgPath)) {
      throw "secedit /export ha terminado con el código $LASTEXITCODE. $($output -join ' ')"
    }
    return , @(Get-Content -LiteralPath $cfgPath -ErrorAction Stop)
  }
  finally {
    Remove-WinEnsTempFiles -Paths $cfgPath
  }
}

# Returns the value of a property in exported security policy lines, converting integers. $null if not present
function Get-SecurityPolicyLineValue {
  param(
    [Parameter()]
    [AllowNull()]
    [string[]]$Lines,
    [Parameter(Mandatory = $true)]
    [string]$Property
  )

  $escapedProperty = [regex]::Escape($Property)
  $line = $Lines | Where-Object { $_ -match "^(?i)$escapedProperty\s*=" } | Select-Object -First 1
  if ($line -and $line -match "=\s*(.*)$") {
    $rawValue = $Matches[1].Trim()
    $number = ConvertTo-PolicyNumber $rawValue
    if ($null -ne $number) {
      if ($number -ge [int]::MinValue -and $number -le [int]::MaxValue) { return [int]$number }
      return $number
    }
    return $rawValue
  }
  return $null
}

# Checks that a property and its value can be written as a single line of a security template.
# Values come from policies or from backup files, so line breaks, section headers and equals signs must be rejected:
# otherwise a manipulated backup could inject arbitrary settings into the template applied by secedit.
# Note: no policy uses the 'Registry Values' area; data of that area containing '=' would be rejected too
function Test-SecurityTemplateEntry {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Property,
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )

  if ($Property -notmatch '^[A-Za-z0-9_][A-Za-z0-9_\\\.\- ]*$') { return $false }
  if ($null -eq $Value) { return $true }
  if ($Value -is [System.Collections.IDictionary] -or $Value -is [PSCustomObject]) { return $false }
  $text = if ($Value -is [System.Collections.IEnumerable] -and $Value -isnot [string]) { ($Value | ForEach-Object { "$_" }) -join ',' } else { "$Value" }
  return ($text.Length -le 8192 -and $text -notmatch '[\x00-\x1F\x7F\[\]=]')
}

# Writes a security template to a new file (UTF-16 LE with BOM, as secedit expects) and returns it open for reading
# only, sharing it only for reading, after checking through that handle that its content is the one written. While the
# returned stream is open nobody can modify, replace or delete the file, so the template that secedit applies is the
# one built here. Close the stream after running secedit
function Open-SecurityTemplateFile {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path,
    [Parameter(Mandatory = $true)]
    [string[]]$Lines
  )

  $encoding = New-Object System.Text.UnicodeEncoding($false, $true)
  [byte[]]$bytes = $encoding.GetPreamble() + $encoding.GetBytes((($Lines -join "`r`n") + "`r`n"))
  $sha = [System.Security.Cryptography.SHA256]::Create()
  try {
    $expectedHash = [System.BitConverter]::ToString($sha.ComputeHash($bytes))
  }
  finally {
    $sha.Dispose()
  }

  # CreateNew fails if the file already exists (for example, created beforehand by someone else)
  $writer = [System.IO.File]::Open($Path, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
  try {
    $writer.Write($bytes, 0, $bytes.Length)
    $writer.Flush()
  }
  finally {
    $writer.Dispose()
  }

  $reader = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
  try {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
      $actualHash = [System.BitConverter]::ToString($sha.ComputeHash($reader))
    }
    finally {
      $sha.Dispose()
    }
    if ($actualHash -ne $expectedHash) {
      throw "La plantilla temporal de seguridad '$Path' se ha modificado antes de aplicarla."
    }
  }
  catch {
    $reader.Dispose()
    throw
  }
  return $reader
}

# Checks with a new export that every setting has the given value. User rights are compared as sets of SIDs.
# Returns $false if the export fails
function Test-SecuritySettingsApplied {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Area,
    [Parameter(Mandatory = $true)]
    [System.Collections.IDictionary]$Settings
  )

  try {
    $exported = Export-SecurityPolicyLines
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Write-Verbose "No se ha podido exportar la configuración de seguridad para comprobarla: $_"
    return $false
  }

  foreach ($property in $Settings.Keys) {
    $expected = $Settings[$property]
    $actual = Get-SecurityPolicyLineValue -Lines $exported -Property $property
    if ($Area -eq 'Privilege Rights') {
      $expectedSet = ConvertTo-NormalizedPrivilegeSet -Source $expected
      $actualSet = ConvertTo-NormalizedPrivilegeSet -Source $actual
      if (-not (Test-PrivilegeSetEqual -Current $actualSet.Tokens -Expected $expectedSet.Tokens)) { return $false }
      continue
    }
    if ($null -eq $expected -or $null -eq $actual) {
      if ($null -ne $expected -or $null -ne $actual) { return $false }
      continue
    }
    $expectedNumber = ConvertTo-PolicyNumber $expected
    $actualNumber = ConvertTo-PolicyNumber $actual
    if ($null -ne $expectedNumber -or $null -ne $actualNumber) {
      if ($expectedNumber -ne $actualNumber) { return $false }
      continue
    }
    if ("$expected".Trim() -ne "$actual".Trim()) { return $false }
  }
  return $true
}

# Applies only the given settings of one area of the security policy, using a minimal template and a
# temporary database. Unlike re-applying the whole exported policy over %windir%\security\local.sdb, it
# does not touch any other setting and does not accumulate settings in a persistent database
function Invoke-SecurityTemplate {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Area,
    [Parameter(Mandatory = $true)]
    [System.Collections.IDictionary]$Settings
  )

  $seceditArea = switch ($Area) {
    'Privilege Rights' { 'USER_RIGHTS' }
    { $_ -in @('System Access', 'Event Audit', 'Registry Values', 'Kerberos Policy', 'System Log', 'Security Log', 'Application Log') } { 'SECURITYPOLICY' }
    default { throw "Área de la política de seguridad no soportada: '$Area'." }
  }

  $lines = New-Object System.Collections.Generic.List[string]
  $lines.Add('[Unicode]')
  $lines.Add('Unicode=yes')
  $lines.Add("[$Area]")
  foreach ($property in $Settings.Keys) {
    $value = $Settings[$property]
    if (-not (Test-SecurityTemplateEntry -Property $property -Value $value)) {
      throw "El valor para '$property' contiene caracteres no permitidos o tiene un formato no válido."
    }
    $text = if ($null -eq $value) { '' } elseif ($value -is [System.Collections.IEnumerable] -and $value -isnot [string]) { ($value | ForEach-Object { "$_" }) -join ',' } else { "$value" }
    $lines.Add(("{0} = {1}" -f $property, $text).TrimEnd())
  }
  $lines.Add('[Version]')
  $lines.Add('signature="$CHICAGO$"')
  $lines.Add('Revision=1')

  $cfgPath = New-WinEnsTempFilePath -Extension '.inf'
  $dbPath = New-WinEnsTempFilePath -Extension '.sdb'
  $logPath = New-WinEnsTempFilePath -Extension '.log'
  $template = $null
  $failure = $null
  try {
    # The template stays open (read only, shared for reading) until secedit has applied it
    $template = Open-SecurityTemplateFile -Path $cfgPath -Lines $lines.ToArray()
    $output = & secedit.exe /configure /db $dbPath /cfg $cfgPath /areas $seceditArea /log $logPath /quiet 2>&1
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

  # The cached export is no longer up to date (also after a failure: part of the template may have been applied).
  # A legacy 'Event Audit' template also changes the audit subcategories, so their cached reading is dropped too
  $script:SecpolLines = $null
  if ($Area -eq 'Event Audit') { $script:AuditPolicyLines = $null }

  if ($failure) {
    # secedit can end with a non-zero code when it only reports warnings (the code has not been confirmed, so any
    # code is checked): the change is accepted only if a new export shows every setting with the value applied
    $applied = $false
    try {
      $applied = Test-SecuritySettingsApplied -Area $Area -Settings $Settings
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      Write-Verbose "No se ha podido comprobar la configuración aplicada: $_"
    }
    if (-not $applied) {
      throw $failure
    }
    Show-Warning -Message "$failure Se ha comprobado que la configuración se ha aplicado, por lo que se continúa." -NoConsole
  }
}
