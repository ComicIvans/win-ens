###############################################################################
# PolicyExecutor.ps1
# Functions to execute common policy types
###############################################################################

#region Helpers

# Compares two policy values. Lists (e.g. REG_MULTI_SZ) are compared element by element,
# instead of using -eq, which filters arrays instead of comparing them
function Test-PolicyValueEqual {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Current,
    [Parameter()]
    [AllowNull()]
    [object]$Expected
  )

  if ($null -eq $Current -and $null -eq $Expected) { return $true }
  if ($null -eq $Current -or $null -eq $Expected) { return $false }

  $currentIsList = $Current -is [System.Collections.IEnumerable] -and $Current -isnot [string]
  $expectedIsList = $Expected -is [System.Collections.IEnumerable] -and $Expected -isnot [string]
  if ($currentIsList -or $expectedIsList) {
    $currentItems = @($Current | ForEach-Object { "$_" })
    $expectedItems = @($Expected | ForEach-Object { "$_" })
    if ($currentItems.Count -ne $expectedItems.Count) { return $false }
    for ($i = 0; $i -lt $currentItems.Count; $i++) {
      if ($currentItems[$i] -ne $expectedItems[$i]) { return $false }
    }
    return $true
  }

  return [bool]($Current -eq $Expected)
}

# Converts a policy value to a 64-bit integer, or returns $null if it is not an integer
function ConvertTo-PolicyNumber {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )

  if ($null -eq $Value -or $Value -is [bool]) { return $null }
  if ($Value -is [System.Collections.IEnumerable] -and $Value -isnot [string]) { return $null }
  $text = "$Value".Trim()
  if ($text -notmatch '^-?\d+$') { return $null }
  return [long]$text
}

# Evaluates the numeric comparison methods (LessOrEqual / GreaterOrEqual), including the optional
# MinimumValue and MaximumValue bounds. Without a lower bound, values such as 0 or -1, which usually
# mean "disabled" (no lockout, passwords never expire, no inactivity limit...), would be accepted
function Test-PolicyNumericValue {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Current,
    [Parameter(Mandatory = $true)]
    [object]$Expected,
    [Parameter(Mandatory = $true)]
    [ValidateSet('LessOrEqual', 'GreaterOrEqual')]
    [string]$Method,
    [Parameter()]
    [AllowNull()]
    [object]$MinimumValue,
    [Parameter()]
    [AllowNull()]
    [object]$MaximumValue,
    [Parameter()]
    [switch]$EnforceExpectedValue
  )

  $currentNumber = ConvertTo-PolicyNumber $Current
  $expectedNumber = ConvertTo-PolicyNumber $Expected
  if ($null -eq $currentNumber -or $null -eq $expectedNumber) { return $false }

  if ($Method -eq 'LessOrEqual' -and $currentNumber -gt $expectedNumber) { return $false }
  if ($Method -eq 'GreaterOrEqual' -and $currentNumber -lt $expectedNumber) { return $false }

  $minimumNumber = ConvertTo-PolicyNumber $MinimumValue
  if ($null -ne $minimumNumber -and $currentNumber -lt $minimumNumber) { return $false }
  $maximumNumber = ConvertTo-PolicyNumber $MaximumValue
  if ($null -ne $maximumNumber -and $currentNumber -gt $maximumNumber) { return $false }

  if ($EnforceExpectedValue -and $currentNumber -ne $expectedNumber) { return $false }
  return $true
}

# Returns the folder for temporary files (created by Main.ps1 inside the tool's protected folder)
function Get-WinEnsTempFolder {
  $folder = if ($Global:TempFolder) { $Global:TempFolder } else { [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\Temp")) }
  if (-not (Test-Path -LiteralPath $folder)) {
    New-Item -Path $folder -ItemType Directory -Force | Out-Null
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
# Values come from policies or from backup files, so line breaks or section headers must be rejected:
# otherwise a manipulated backup could inject arbitrary settings into the template applied by secedit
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
  return ($text.Length -le 8192 -and $text -notmatch '[\x00-\x1F\x7F\[\]]')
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
  try {
    Set-Content -LiteralPath $cfgPath -Value $lines -Encoding Unicode -ErrorAction Stop
    $output = & secedit.exe /configure /db $dbPath /cfg $cfgPath /areas $seceditArea /log $logPath /quiet 2>&1
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0) {
      $detail = if (Test-Path -LiteralPath $logPath) { (Get-Content -LiteralPath $logPath -Tail 15 -ErrorAction SilentlyContinue) -join ' ' } else { $output -join ' ' }
      throw "secedit /configure ha terminado con el código $exitCode. $detail"
    }
  }
  finally {
    Remove-WinEnsTempFiles -Paths @($cfgPath, $dbPath, $logPath)
  }

  # The cached export is no longer up to date
  $Global:SecpolLines = $null
}

# Converts a service start type (name or number) to the number used in the registry 'Start' value.
# Returns $null if it is not a valid start type
function ConvertTo-ServiceStartValue {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )

  if ($null -eq $Value) { return $null }
  $number = ConvertTo-PolicyNumber $Value
  if ($null -ne $number) {
    if ($number -ge 0 -and $number -le 4) { return [int]$number }
    return $null
  }
  switch ("$Value") {
    'Boot' { return 0 }
    'System' { return 1 }
    'Automatic' { return 2 }
    'Manual' { return 3 }
    'Disabled' { return 4 }
  }
  return $null
}

# Checks that a value read from a backup file has the type expected by a registry policy
function Test-RegistryBackupValue {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value,
    [Parameter(Mandatory = $true)]
    [string]$ValueKind
  )

  if ($null -eq $Value) { return $true }
  switch ($ValueKind) {
    { $_ -in @('DWord', 'QWord') } { return ($null -ne (ConvertTo-PolicyNumber $Value)) }
    { $_ -in @('String', 'ExpandString') } { return ($Value -is [string] -or $null -ne (ConvertTo-PolicyNumber $Value)) }
    'MultiString' {
      if ($Value -is [string]) { return $true }
      if ($Value -is [System.Collections.IEnumerable]) {
        foreach ($item in $Value) { if ($item -isnot [string]) { return $false } }
        return $true
      }
      return $false
    }
    default { return $false }
  }
}

#endregion

# Handles the execution of custom policies
function Invoke-CustomPolicy {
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
    [ValidateSet('Initialize', 'Test', 'Backup', 'Set', 'Restore', 'Assert')]
    [string]$Action
  )

  # Check if the required functions are defined
  $requiredFunctions = @(
    "Initialize-Policy",
    "Test-Policy",
    "Backup-Policy",
    "Set-Policy",
    "Restore-Policy",
    "Assert-Policy"
  )

  foreach ($function in $requiredFunctions) {
    if (-not (Get-Command -Name $function -ErrorAction SilentlyContinue)) {
      Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] La función '$function' no está definida en la política."
      return
    }
  }

  if (-not $PolicyMeta.Initialized -and $Action -ne "Initialize") {
    Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no ha sido inicializada, por lo que no se ejecutará la acción." -NoConsole
    return
  }

  # Perform the action
  switch ($Action) {
    "Initialize" {
      # Initialize the policy
      try {
        Initialize-Policy
      }
      catch {
        Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Error al inicializar la política: $_"
        return
      }

      $PolicyMeta.Initialized = $true
    }
    "Test" {
      try {
        Test-Policy
      }
      catch {
        Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Error al comprobar la política: $_"
        return
      }
    }
    "Backup" {
      Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Creando copia de respaldo..." -NoConsole
      try {
        Backup-Policy
      }
      catch {
        Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Error al crear la copia de respaldo: $_"
        return
      }
    }
    "Set" {
      if ($PolicyMeta.IsValid) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política ya cumplía con el perfil."
      }
      else {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Ajustando política..." -NoConsole
        try {
          Set-Policy
        }
        catch {
          Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Error al ajustar la política: $_"
          return
        }
        Show-Success "[$GroupName] [$($PolicyInfo.Name)] Política ajustada correctamente."
      }
    }
    "Restore" {
      if (Assert-Policy) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política ya tenía el valor original. No se realizará ninguna acción."
      }
      else {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Restaurando copia de respaldo..." -NoConsole
        try {
          Restore-Policy
        }
        catch {
          Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Error al restaurar la política: $_"
          return
        }
        Show-Success "[$GroupName] [$($PolicyInfo.Name)] Copia de respaldo restaurada correctamente."
      }
    }
    "Assert" {
      if (-not (Assert-Policy)) {
        $Global:AnyPolicyNotValidated = $true
        switch ($Global:Info.Action) {
          "Set" {
            Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política se encuentra desajustada. Reintentando..."
            Set-Policy
          }
          "Restore" {
            Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no tiene el valor original. Reintentando..."
            Restore-Policy
          }
        }
      }
    }
    Default {
      Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Acción '$($Action)' no soportada."
      return
    }
  }

  # Clean all required functions
  foreach ($function in $requiredFunctions) {
    Remove-Item Function:\$function -ErrorAction SilentlyContinue
  }
}


# Handles the execution of registry-based policies
function Invoke-RegistryPolicy {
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
    [ValidateSet('Initialize', 'Test', 'Backup', 'Set', 'Restore', 'Assert')]
    [string]$Action
  )

  if (-not $PolicyMeta.Initialized -and $Action -ne "Initialize") {
    Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no ha sido inicializada, por lo que no se ejecutará la acción." -NoConsole
    return
  }

  switch ($Action) {
    "Initialize" {
      # Get current registry value
      try {
        $PolicyMeta.CurrentValue = (Get-ItemProperty -Path $PolicyMeta.Path -Name $PolicyMeta.Property -ErrorAction Stop) | Select-Object -ExpandProperty $PolicyMeta.Property
        if ($null -eq $PolicyMeta.CurrentValue) {
          if ($PolicyMeta.ValueKind -eq "MultiString") {
            $PolicyMeta.CurrentValue = @()
          }
          elseif ($PolicyMeta.ValueKind -eq "String") {
            $PolicyMeta.CurrentValue = ""
          }
        }
      }
      catch {
        $PolicyMeta.CurrentValue = $null
      }

      # Validate current value against policy
      $PolicyMeta.IsValid = $false

      switch ($PolicyMeta.ComparisonMethod) {
        "AllowedValues" {
          if ($null -eq $PolicyMeta.AllowedValues) {
            Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No se han definido valores permitidos para esta política."
            return
          }
          elseif ($PolicyMeta.AllowedValues -contains $PolicyMeta.CurrentValue) {
            if (-not $Global:Config.EnforceMinimumPolicyValues -or $PolicyMeta.CurrentValue -eq $PolicyMeta.ExpectedValue) {
              $PolicyMeta.IsValid = $true
            }
          }
        }
        { $_ -in @("GreaterOrEqual", "LessOrEqual") } {
          $PolicyMeta.IsValid = Test-PolicyNumericValue -Current $PolicyMeta.CurrentValue -Expected $PolicyMeta.ExpectedValue -Method $PolicyMeta.ComparisonMethod `
            -MinimumValue $PolicyMeta.MinimumValue -MaximumValue $PolicyMeta.MaximumValue -EnforceExpectedValue:([bool]$Global:Config.EnforceMinimumPolicyValues)
        }
        "ExactSet" {
          function ConvertTo-NormalizedSet {
            param (
              [Parameter()]
              [object]$Source
            )

            if ($null -eq $Source) { return , @() }

            $items =
            if ($Source -is [string]) { $Source.Split(',', [System.StringSplitOptions]::RemoveEmptyEntries) }
            elseif ($Source -is [System.Array]) { $Source }
            else { @($Source) }

            $tokens = foreach ($v in $items) {
              $t = $v.ToString().Trim()
              if (-not $t) { continue }
              $t
            }

            return , (@(@($tokens) | Sort-Object -Unique))
          }

          # Normalize current and expected values to sets
          $currentSet = ConvertTo-NormalizedSet -Source $PolicyMeta.CurrentValue
          $expectedSet = ConvertTo-NormalizedSet -Source $PolicyMeta.ExpectedValue

          $PolicyMeta.IsValid = ($null -eq $PolicyMeta.CurrentValue -and $null -eq $PolicyMeta.ExpectedValue)
          # Compare as sets
          if ($null -ne $PolicyMeta.CurrentValue -and $null -ne $PolicyMeta.ExpectedValue) {
            $PolicyMeta.IsValid = -not (Compare-Object -ReferenceObject $currentSet -DifferenceObject $expectedSet)
          }
        }
        "NotEmpty" {
          if ($null -ne $PolicyMeta.CurrentValue -and $PolicyMeta.CurrentValue.ToString().Trim() -ne '') {
            $PolicyMeta.IsValid = $true
          }
        }
        Default {
          Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Método de comparación '$($PolicyMeta.ComparisonMethod)' no soportado."
          return
        }
      }

      $PolicyMeta.Initialized = $true
    }
    "Test" {
      Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $PolicyMeta.ExpectedValue -CurrentValue $PolicyMeta.CurrentValue -ValidValue:$PolicyMeta.IsValid
    }
    "Backup" {
      # Take a backup
      Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Creando copia de respaldo..." -NoConsole
      $Backup[$PolicyInfo.Name] = $PolicyMeta.CurrentValue
      Save-Backup
    }
    "Set" {
      if ($PolicyMeta.IsValid) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política ya cumplía con el perfil."
      }
      else {
        # Apply the policy
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Ajustando política..." -NoConsole
        try {
          # Verify if the registry path exists
          if (-not (Test-Path -Path $PolicyMeta.Path)) {
            Show-Info -Message "La ruta de registro '$($PolicyMeta.Path)' no existe. Creándola..." -NoConsole
            New-RegistryPath -Path $PolicyMeta.Path
          }

          if ($null -eq $PolicyMeta.ExpectedValue) {
            if (Get-ItemProperty -Path $PolicyMeta.Path -Name $PolicyMeta.Property -ErrorAction SilentlyContinue) {
              Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Se eliminará la propiedad del registro." -NoConsole
              Remove-ItemProperty -Path $PolicyMeta.Path -Name $PolicyMeta.Property -ErrorAction Stop
            }
            else {
              Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La propiedad '$($PolicyMeta.Property)' ya estaba eliminada, por lo que no se ha realizado ninguna acción." -NoConsole
            }
          }
          else {
            New-ItemProperty -Path $PolicyMeta.Path -Name $PolicyMeta.Property -Value $PolicyMeta.ExpectedValue -Type $PolicyMeta.ValueKind -ErrorAction Stop -Force | Out-Null
          }
          Show-Success "[$GroupName] [$($PolicyInfo.Name)] Política ajustada correctamente."
        }
        catch {
          Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No se ha podido ajustar la política: $_"
          return
        }
      }
    }
    "Restore" {
      if (Test-PolicyValueEqual -Current $PolicyMeta.CurrentValue -Expected $Backup[$PolicyInfo.Name]) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política ya tenía el valor original. No se realizará ninguna acción."
      }
      else {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Restaurando copia de respaldo..." -NoConsole
        try {
          if (-not (Test-RegistryBackupValue -Value $Backup[$PolicyInfo.Name] -ValueKind $PolicyMeta.ValueKind)) {
            throw "El valor de la copia de respaldo no es válido para un valor de registro de tipo '$($PolicyMeta.ValueKind)'."
          }
          if ($null -eq $Backup[$PolicyInfo.Name]) {
            if (Get-ItemProperty -Path $PolicyMeta.Path -Name $PolicyMeta.Property -ErrorAction SilentlyContinue) {
              Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Se eliminará la propiedad del registro." -NoConsole
              Remove-ItemProperty -Path $PolicyMeta.Path -Name $PolicyMeta.Property -ErrorAction Stop
            }
            else {
              Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La propiedad '$($PolicyMeta.Property)' ya estaba eliminada, por lo que no se ha realizado ninguna acción." -NoConsole
            }
          }
          else {
            New-ItemProperty -Path $PolicyMeta.Path -Name $PolicyMeta.Property -Value $Backup[$PolicyInfo.Name] -Type $PolicyMeta.ValueKind -ErrorAction Stop -Force | Out-Null
          }
          Show-Success "[$GroupName] [$($PolicyInfo.Name)] Copia de respaldo restaurada."
        }
        catch {
          Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No se ha podido restaurar la copia de respaldo: $_"
          return
        }
      }
    }
    "Assert" {
      Invoke-RegistryPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Initialize"
      switch ($Global:Info.Action) {
        "Set" {
          if (-not $PolicyMeta.IsValid) {
            $Global:AnyPolicyNotValidated = $true
            Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política se encuentra desajustada. Reintentando..."
            Invoke-RegistryPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Set"
          }
        }
        "Restore" {
          $isValid =
          if ($PolicyMeta.ComparisonMethod -eq "ExactSet") {
            function ConvertTo-NormalizedSet {
              param (
                [Parameter()]
                [object]$Source
              )

              if ($null -eq $Source) { return , @() }

              $items =
              if ($Source -is [string]) { $Source.Split(',', [System.StringSplitOptions]::RemoveEmptyEntries) }
              elseif ($Source -is [System.Array]) { $Source }
              else { @($Source) }

              $tokens = foreach ($v in $items) {
                $t = $v.ToString().Trim()
                if (-not $t) { continue }
                $t
              }

              return , (@(@($tokens) | Sort-Object -Unique))
            }
            $currentSet = ConvertTo-NormalizedSet -Source $PolicyMeta.CurrentValue
            $expectedSet = ConvertTo-NormalizedSet -Source $Backup[$PolicyInfo.Name]
            -not (Compare-Object -ReferenceObject $currentSet -DifferenceObject $expectedSet)
          }
          else {
            Test-PolicyValueEqual -Current $PolicyMeta.CurrentValue -Expected $Backup[$PolicyInfo.Name]
          }
          if (-not $isValid) {
            $Global:AnyPolicyNotValidated = $true
            Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no tiene el valor original. Reintentando..."
            Invoke-RegistryPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Restore"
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
    [ValidateSet('Initialize', 'Test', 'Backup', 'Set', 'Restore', 'Assert')]
    [string]$Action
  )

  # Exports the security policy once and caches it in $Global:SecpolLines. The cache is cleared after
  # every change (Invoke-SecurityTemplate) and before every validation iteration
  function Read-Secpol {
    if ($null -eq $Global:SecpolLines) {
      try {
        $Global:SecpolLines = Export-SecurityPolicyLines
      }
      catch {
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
    if (-not (Test-SecurityTemplateEntry -Property $PolicyMeta.Property -Value $Value)) {
      throw "El valor '$Value' contiene caracteres no permitidos o tiene un formato no válido para '$($PolicyMeta.Property)'."
    }
    $settings = [ordered]@{}
    $settings[$PolicyMeta.Property] = $Value
    Invoke-SecurityTemplate -Area $PolicyMeta.Area -Settings $settings
  }

  if (-not $PolicyMeta.Initialized -and $Action -ne "Initialize") {
    Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no ha sido inicializada, por lo que no se ejecutará la acción." -NoConsole
    return
  }

  switch ($Action) {
    "Initialize" {
      if (-not (Read-Secpol)) { return }

      # Get the current value of the property
      $PolicyMeta.CurrentValue = Get-SecurityPolicyLineValue -Lines $Global:SecpolLines -Property $PolicyMeta.Property

      $PolicyMeta.IsValid = $false
      switch ($PolicyMeta.ComparisonMethod) {
        "AllowedValues" {
          if ($PolicyMeta.AllowedValues -contains $PolicyMeta.CurrentValue) {
            if (-not $Global:Config.EnforceMinimumPolicyValues -or $PolicyMeta.CurrentValue -eq $PolicyMeta.ExpectedValue) {
              $PolicyMeta.IsValid = $true
            }
          }
        }
        { $_ -in @("GreaterOrEqual", "LessOrEqual") } {
          $PolicyMeta.IsValid = Test-PolicyNumericValue -Current $PolicyMeta.CurrentValue -Expected $PolicyMeta.ExpectedValue -Method $PolicyMeta.ComparisonMethod `
            -MinimumValue $PolicyMeta.MinimumValue -MaximumValue $PolicyMeta.MaximumValue -EnforceExpectedValue:([bool]$Global:Config.EnforceMinimumPolicyValues)
        }
        "PrivilegeSet" {
          function ConvertTo-SidToken {
            param(
              [string]$Identity,
              [string]$context
            )

            try {
              $sid = (New-Object System.Security.Principal.NTAccount($Identity)).Translate([System.Security.Principal.SecurityIdentifier]).Value
              return "*$sid"
            }
            catch {
              if (-not $Global:Config.RemoveUnknownPrivilegeSetEntries) {
                Exit-WithError -Message "[$GroupName] [$($PolicyInfo.Name)] No se pudo convertir '$Identity', $context, a su SID. Para poder ajustar la política, habilita 'RemoveUnknownPrivilegeSetEntries' en la configuración."
              }
              return
            }
          }

          function ConvertTo-NormalizedPrivilegeSet {
            param(
              [object]$Source,
              [string]$contextForErrors
            )
        
            if ($null -eq $Source) { return , @() }

            $items =
            if ($Source -is [string]) { $Source.Split(',', [System.StringSplitOptions]::RemoveEmptyEntries) }
            elseif ($Source -is [System.Array]) { $Source }
            else { @($Source) }

            $tokens = foreach ($raw in $items) {
              $t = $raw.ToString().Trim()
              if (-not $t) { continue }
              # Allow already-SID tokens (start with '*') as-is; otherwise try to convert to SID
              $sidToken = if ($t[0] -eq '*') { $t } else { ConvertTo-SidToken -Identity $t -context $contextForErrors }
              # If conversion failed and removal of unknown entries is enabled, skip it
              if ($null -eq $sidToken -and $Global:Config.RemoveUnknownPrivilegeSetEntries) { continue }
              # If conversion failed and removal is not enabled, keep the original token
              elseif ($null -eq $sidToken) { $sidToken = $t }
              $sidToken
            }

            return , (@(@($tokens) | Sort-Object -Unique))
          }

          $currentSet = ConvertTo-NormalizedPrivilegeSet -Source $PolicyMeta.CurrentValue -contextForErrors "presente en '$($PolicyMeta.Property)' dentro de la configuración de seguridad del sistema"
          $expectedSet = ConvertTo-NormalizedPrivilegeSet -Source $PolicyMeta.ExpectedValue -contextForErrors "presente en los valores esperados para la política"
      
          $PolicyMeta.IsValid = -not (Compare-Object -ReferenceObject $currentSet -DifferenceObject $expectedSet)

          if ($null -ne $PolicyMeta.CurrentValue) {
            $PolicyMeta.CurrentValue = $currentSet -join ","
          }
          $PolicyMeta.ExpectedValue = ($expectedSet -join ",")
        }
        "NotEmpty" {
          if ($null -ne $PolicyMeta.CurrentValue -and $PolicyMeta.CurrentValue.ToString().Trim() -ne '') {
            $PolicyMeta.IsValid = $true
          }
        }
        Default {
          Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Método de comparación '$($PolicyMeta.ComparisonMethod)' no soportado."
          return
        }
      }

      $PolicyMeta.Initialized = $true
    }
    "Test" {
      Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $PolicyMeta.ExpectedValue -CurrentValue $PolicyMeta.CurrentValue -ValidValue:($PolicyMeta.IsValid)
    }
    "Backup" {
      # Backup
      Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Creando copia de respaldo..." -NoConsole
      $Backup[$PolicyInfo.Name] = $PolicyMeta.CurrentValue
      Save-Backup
    }
    "Set" {
      if ($PolicyMeta.IsValid) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política ya cumplía con el perfil."
      }
      else {
        # Apply only this setting, with a minimal template and a temporary database
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Ajustando política..." -NoConsole
        try {
          Set-SecurityPolicyValue -Value $PolicyMeta.ExpectedValue
          Show-Success "[$GroupName] [$($PolicyInfo.Name)] Política ajustada correctamente."
        }
        catch {
          Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No se ha podido ajustar la política: $_"
          return
        }
      }
    }
    "Restore" {
      $backupValue = $Backup[$PolicyInfo.Name]
      if (Test-PolicyValueEqual -Current $PolicyMeta.CurrentValue -Expected $backupValue) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política ya tenía el valor original. No se realizará ninguna acción."
      }
      elseif ($null -eq $backupValue -and $PolicyMeta.Area -ne 'Privilege Rights') {
        # secedit cannot remove a setting from the policy: an empty value is only meaningful for user rights
        Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no tenía un valor definido originalmente y no se puede eliminar con secedit, por lo que se mantiene el valor actual."
      }
      else {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Restaurando copia de respaldo..." -NoConsole
        try {
          Set-SecurityPolicyValue -Value $backupValue
          Show-Success "[$GroupName] [$($PolicyInfo.Name)] Copia de respaldo restaurada."
        }
        catch {
          Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No se ha podido restaurar la copia de respaldo: $_"
          return
        }
      }
    }
    "Assert" {
      Invoke-SecurityPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Initialize"
      switch ($Global:Info.Action) {
        "Set" {
          if (-not $PolicyMeta.IsValid) {
            $Global:AnyPolicyNotValidated = $true
            Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política se encuentra desajustada. Reintentando..."
            Invoke-SecurityPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Set"
          }
        }
        "Restore" {
          $backupValue = $Backup[$PolicyInfo.Name]
          $restorable = $null -ne $backupValue -or $PolicyMeta.Area -eq 'Privilege Rights'
          if ($restorable -and -not (Test-PolicyValueEqual -Current $PolicyMeta.CurrentValue -Expected $backupValue)) {
            $Global:AnyPolicyNotValidated = $true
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

# Handles the execution of service policies
function Invoke-ServicePolicy {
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
    [ValidateSet('Initialize', 'Test', 'Backup', 'Set', 'Restore', 'Assert')]
    [string]$Action
  )

  if (-not $PolicyMeta.Initialized -and $Action -ne "Initialize") {
    Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no ha sido inicializada, por lo que no se ejecutará la acción." -NoConsole
    return
  }

  switch ($Action) {
    "Initialize" {
      # Detect service presence
      $svc = Get-Service -Name $PolicyMeta.ServiceName -ErrorAction SilentlyContinue
      if (-not $svc) {
        $PolicyMeta.IsValid = $true
        return
      }
      $PolicyMeta.CurrentValue = $svc.StartType
      $PolicyMeta.IsValid = $null -ne (ConvertTo-ServiceStartValue $PolicyMeta.CurrentValue) -and
        (ConvertTo-ServiceStartValue $PolicyMeta.CurrentValue) -eq (ConvertTo-ServiceStartValue $PolicyMeta.ExpectedValue)

      $PolicyMeta.Initialized = $true
    }
    "Test" {
      Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $PolicyMeta.ExpectedValue -CurrentValue $PolicyMeta.CurrentValue -ValidValue:$PolicyMeta.IsValid
    }
    "Backup" {
      # Take a backup
      Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Creando copia de respaldo..." -NoConsole
      $Backup[$PolicyInfo.Name] = $PolicyMeta.CurrentValue
      Save-Backup
    }
    "Set" {
      if ($PolicyMeta.IsValid) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política ya cumplía con el perfil."
      }
      else {
        # Apply the policy
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Ajustando política..." -NoConsole
        try {
          Set-Service -Name $PolicyMeta.ServiceName -StartupType $PolicyMeta.ExpectedValue -ErrorAction Stop
          Show-Success "[$GroupName] [$($PolicyInfo.Name)] Política ajustada correctamente."
        }
        catch {
          # Fallback: try to set StartupType via registry 'Start' value
          try {
            $targetStart = ConvertTo-ServiceStartValue $PolicyMeta.ExpectedValue
            if ($null -eq $targetStart) {
              Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Tipo de inicio esperado '$($PolicyMeta.ExpectedValue)' no soportado para ajuste por registro."
              return
            }

            $svcRegPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$($PolicyMeta.ServiceName)"
            if (-not (Test-Path -Path $svcRegPath)) {
              Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No existe la clave de servicio en el registro: $svcRegPath"
              return
            }

            New-ItemProperty -Path $svcRegPath -Name 'Start' -Value $targetStart -PropertyType DWord -Force -ErrorAction Stop | Out-Null
            Show-Success "[$GroupName] [$($PolicyInfo.Name)] Política ajustada correctamente."
          }
          catch {
            Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No se ha podido ajustar la política a través del registro: $_"
            return
          }
        }
      }
    }
    "Restore" {
      if ($null -eq $Backup[$PolicyInfo.Name]) {
        Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La copia de respaldo no contiene un valor para este servicio, por lo que se mantiene el valor actual."
        return
      }
      # The backup file could have been modified: accept only valid start types (0-4 or their names)
      $backupStart = ConvertTo-ServiceStartValue $Backup[$PolicyInfo.Name]
      if ($null -eq $backupStart) {
        Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] La copia de respaldo contiene un tipo de inicio no válido: '$($Backup[$PolicyInfo.Name])'."
        return
      }
      if ((ConvertTo-ServiceStartValue $PolicyMeta.CurrentValue) -eq $backupStart) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política ya tenía el valor original. No se realizará ninguna acción."
      }
      else {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Restaurando copia de respaldo..." -NoConsole
        try {
          Set-Service -Name $PolicyMeta.ServiceName -StartupType $backupStart -ErrorAction Stop
          Show-Success "[$GroupName] [$($PolicyInfo.Name)] Copia de respaldo restaurada."
        }
        catch {
          # Fallback: try to set StartupType via registry 'Start' value
          try {
            $svcRegPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$($PolicyMeta.ServiceName)"
            if (-not (Test-Path -Path $svcRegPath)) {
              Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No existe la clave de servicio en el registro: $svcRegPath"
              return
            }

            New-ItemProperty -Path $svcRegPath -Name 'Start' -Value $backupStart -PropertyType DWord -Force -ErrorAction Stop | Out-Null
            Show-Success "[$GroupName] [$($PolicyInfo.Name)] Copia de respaldo restaurada."
          }
          catch {
            Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No se ha podido restaurar la copia de respaldo a través del registro: $_"
            return
          }
        }
      }
    }
    "Assert" {
      Invoke-ServicePolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Initialize"
      switch ($Global:Info.Action) {
        "Set" {
          if (-not $PolicyMeta.IsValid) {
            $Global:AnyPolicyNotValidated = $true
            Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política se encuentra desajustada. Reintentando..."
            Invoke-ServicePolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Set"
          }
        }
        "Restore" {
          if ($null -ne $Backup[$PolicyInfo.Name] -and (ConvertTo-ServiceStartValue $PolicyMeta.CurrentValue) -ne (ConvertTo-ServiceStartValue $Backup[$PolicyInfo.Name])) {
            $Global:AnyPolicyNotValidated = $true
            Show-Warning -Message "[$GroupName] [$($PolicyInfo.Name)] La política no tiene el valor original. Reintentando..."
            Invoke-ServicePolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Restore"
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