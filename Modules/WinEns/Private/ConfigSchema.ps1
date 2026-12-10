###############################################################################
# ConfigSchema.ps1
# Single definition of the keys of config.json: name, default value, type,
# limits and description. The defaults of Get-LocalConfig, the validation of a
# loaded file, the descriptions of Show-Config and the configuration table of
# the README (tools/Update-ConfigTable.ps1, checked by tests/Docs.Tests.ps1)
# are all derived from it. It has no dependencies, so it can be dot-sourced on
# its own (the tool and the documentation test do that)
###############################################################################

# Keys of config.json, in the order they are written to the file. The objects (and their default values) are created
# again on every call, so that a configuration never shares a dictionary or an array with another one.
# Types: Boolean, Integer (Minimum), String, StringList, AutoBoolean ('auto', true or false), Delimiter ('auto' or one
# character), PolicyExceptions and ScriptsEnabled (dictionaries with their own rules).
# Description is Markdown (README); Show-Config prints it without the Markdown marks (ConvertTo-ConfigPlainText).
# DefaultText, when present, replaces the default value in the README table
function Get-ConfigSchema {
  $entries = @(
    @{
      Name        = 'EnforceMinimumPolicyValues'
      Type        = 'Boolean'
      Default     = $false
      Description = 'Si está activado, se exige exactamente el valor del perfil. Si no, se aceptan los valores más estrictos (por ejemplo, una longitud mínima de contraseña mayor) y cualquiera de los valores permitidos.'
    }
    @{
      Name        = 'TestOnlyEnabled'
      Type        = 'Boolean'
      Default     = $false
      Description = 'Si está activado, `Test` solo comprueba las políticas habilitadas en `ScriptsEnabled`. Si no, comprueba todas las políticas (también las deshabilitadas) de los perfiles y grupos que figuran en `ScriptsEnabled`.'
    }
    @{
      Name        = 'SaveResultsAsCSV'
      Type        = 'Boolean'
      Default     = $false
      Description = 'Guarda en `Logs` un CSV con el resultado de cada comprobación, con la medida del ENS de cada política.'
    }
    @{
      Name        = 'SaveEvidenceReport'
      Type        = 'Boolean'
      Default     = $true
      Description = 'Guarda en `Logs` el informe de evidencias de cada comprobación y su hash (ver [Informe de evidencias](#informe-de-evidencias)).'
    }
    @{
      Name        = 'StopOnProfileError'
      Type        = 'Boolean'
      Default     = $true
      Description = 'Detiene la ejecución ante cualquier error en un perfil, grupo o política. Si está desactivado, se continúa con el resto y la ejecución termina con el código `3`.'
    }
    @{
      Name        = 'MaxValidationIterations'
      Type        = 'Integer'
      Default     = 5
      Minimum     = 1
      Description = 'Número máximo de rondas para validar que todas las políticas se han aplicado o restaurado. Debe ser `1` o más: la validación no se puede omitir.'
    }
    @{
      Name        = 'RemoveUnknownPrivilegeSetEntries'
      Type        = 'Boolean'
      Default     = $false
      Description = 'En los derechos de usuario (`PrivilegeSet`), solo afecta a `Set`: si el valor esperado contiene cuentas o grupos cuyo nombre no se puede traducir a un SID en este equipo, los quita de la lista que se escribe. Si está desactivado, la política no se aplica (se produce un error) y se indica que se active esta opción. Al comprobar, las entradas del equipo que no se pueden traducir a un SID hacen que la política no cumpla, sin detener la ejecución.'
    }
    @{
      Name        = 'CreateRestorePoint'
      Type        = 'Boolean'
      Default     = $true
      Description = 'Crea un punto de restauración del sistema antes de aplicar un perfil (ver [Simulación y protección del acceso](#simulación-y-protección-del-acceso)).'
    }
    @{
      Name        = 'LegalNoticeCaption'
      Type        = 'String'
      Default     = ''
      Description = 'Título del aviso legal de inicio de sesión (ver [Aviso legal de inicio de sesión](#aviso-legal-de-inicio-de-sesión)).'
    }
    @{
      Name        = 'LegalNoticeText'
      Type        = 'String'
      Default     = ''
      Description = 'Texto del aviso legal de inicio de sesión.'
    }
    @{
      Name        = 'AdministratorAccountName'
      Type        = 'String'
      Default     = ''
      Description = 'Nombre que debe tener la cuenta integrada de administrador. Si está vacío, solo se comprueba que no conserva el nombre predeterminado y la herramienta no la renombra: queda como acción manual. Conviene un nombre que no sea fácil de adivinar.'
    }
    @{
      Name        = 'GuestAccountName'
      Type        = 'String'
      Default     = ''
      Description = 'Nombre que debe tener la cuenta integrada de invitado. Si está vacío, solo se comprueba que no conserva el nombre predeterminado y la herramienta no la renombra: queda como acción manual.'
    }
    @{
      Name        = 'VirtualMachineExceptions'
      Type        = 'Boolean'
      Default     = $true
      Description = 'En una máquina virtual, las políticas que deshabilitarían los servicios de integración con el hipervisor (las que tienen `AccessRisk` `VirtualMachine`, como `HvHost` o los `vmic*`) se tratan como una excepción justificada: `Test` no las cuenta como incumplidas y `Set` no las aplica. Si está desactivado, se tratan como el resto.'
    }
    @{
      Name        = 'StopDisabledServices'
      Type        = 'Boolean'
      Default     = $false
      Description = 'Si está activado, `Set` detiene los servicios que deshabilita y que están en ejecución. Si no, siguen en ejecución hasta que se reinicia el equipo y se indican como pendientes de reinicio.'
    }
    @{
      Name        = 'BitLockerUsedSpaceOnly'
      Type        = 'Boolean'
      Default     = $false
      Description = 'Al cifrar la unidad del sistema con BitLocker, cifra solo el espacio usado (más rápido). Si está desactivado, se cifra la unidad completa, que también protege los restos de datos borrados que quedan en el espacio libre.'
    }
    @{
      Name        = 'BitLockerRecoveryFolder'
      Type        = 'String'
      Default     = ''
      Description = 'Carpeta que se propone para guardar la clave de recuperación de BitLocker (por ejemplo, en una unidad extraíble cifrada con BitLocker To Go o en una carpeta de red: `FVE_RdvDenyWriteAccess` deja en solo lectura las unidades extraíbles sin cifrar). Solo se usa como propuesta en la pregunta interactiva: el cifrado nunca se activa sin ella.'
    }
    @{
      Name        = 'PasswordNeverExpiresExclusions'
      Type        = 'StringList'
      Default     = @()
      Description = 'Cuentas locales (nombre o SID) a las que la política `Pwd_ExpireEnabled` no quita nunca la opción "La contraseña nunca expira", por ejemplo, cuentas que usa una aplicación con la contraseña guardada. Se indican como acción manual. Ejemplo: `["svc_backup", "S-1-5-21-...-1001"]`.'
    }
    @{
      Name        = 'UpdateMaxDays'
      Type        = 'Integer'
      Default     = 30
      Minimum     = 1
      Description = 'Número máximo de días desde la última actualización de seguridad o acumulativa instalada para que la política `Update_Level` se cumpla (30, como CLARA).'
    }
    @{
      Name        = 'LogRetentionDays'
      Type        = 'Integer'
      Default     = 0
      Minimum     = 0
      Description = 'Días que se conservan los archivos de la carpeta `Logs` (registros, resultados e informes de evidencias). Al arrancar, se eliminan los más antiguos. Con `0` no se elimina nunca nada, y la organización decide cuánto tiempo los conserva.'
    }
    @{
      Name        = 'AsciiOutput'
      Type        = 'AutoBoolean'
      Default     = 'auto'
      Description = 'Con `true`, la consola muestra solo caracteres ASCII (sin símbolos ni marcos de dibujo); con `false`, usa siempre los símbolos; con `"auto"`, la herramienta decide según la consola en la que se ejecuta.'
    }
    @{
      Name        = 'CsvDelimiter'
      Type        = 'Delimiter'
      Default     = 'auto'
      Description = 'Separador del CSV de resultados: un único carácter (por ejemplo, `";"`) o `"auto"`, que usa el separador de listas de la configuración regional del equipo (`;` en español), para que Excel lo abra en columnas.'
    }
    @{
      Name        = 'PolicyExceptions'
      Type        = 'PolicyExceptions'
      Default     = [ordered]@{}
      Description = 'Excepciones a políticas, por perfil: `{ "<perfil>": { "<política>": { "Justification": "...", "ApprovedBy": "...", "Date": "AAAA-MM-DD", "Value": ... } } }`. `Justification` (texto no vacío) y `Date` (fecha `AAAA-MM-DD`) son obligatorias; `ApprovedBy` es opcional. Sin `Value`, la política es una excepción justificada: `Test` la muestra como "Excepción justificada" (no como incumplida) y `Set` y `Restore` no la modifican. Con `Value`, ese valor sustituye al esperado del perfil, la política se comprueba y se aplica con él y los informes la marcan como "Excepción (valor alternativo)". Los valores de la plantilla del CCN que son discutibles se mantienen por defecto: apartarse de ellos es una decisión de la organización, que asume el riesgo y debe dejarla justificada aquí. Un campo desconocido (por ejemplo, `Value` mal escrito) detiene la ejecución.'
    }
    @{
      Name        = 'ScriptsEnabled'
      Type        = 'ScriptsEnabled'
      Default     = [ordered]@{}
      DefaultText = 'Todas habilitadas'
      Description = 'Políticas habilitadas, por perfil y grupo: `{ "<perfil>": { "<grupo>": { "<política>": true } } }`. `Set` solo aplica las habilitadas (`true`); `Restore` no la tiene en cuenta, porque se basa en el contenido de la copia.'
    }
  )

  foreach ($entry in $entries) {
    [PSCustomObject]@{
      Name        = $entry.Name
      Type        = $entry.Type
      Default     = $entry.Default
      Minimum     = $(if ($entry.ContainsKey('Minimum')) { $entry.Minimum } else { $null })
      DefaultText = $(if ($entry.ContainsKey('DefaultText')) { $entry.DefaultText } else { $null })
      Description = $entry.Description
    }
  }
}

# Ordered dictionary with the default value of every key (ScriptsEnabled empty: Get-LocalConfig fills it)
function Get-ConfigDefault {
  $defaults = [ordered]@{}
  foreach ($entry in @(Get-ConfigSchema)) {
    # Assigned with the comma operator would wrap it: an empty array must stay an empty array
    $defaults[$entry.Name] = $entry.Default
  }
  return $defaults
}

# Template object of the configuration (one property per key with its default value), for code that needs an object
function Get-ConfigTemplate {
  $template = [PSCustomObject]@{}
  foreach ($entry in @(Get-ConfigSchema)) {
    $template | Add-Member -MemberType NoteProperty -Name $entry.Name -Value $entry.Default
  }
  return $template
}

# Text without the Markdown marks of a description (backticks and links), for the console
function ConvertTo-ConfigPlainText {
  param(
    [Parameter(Mandatory = $true)]
    [AllowEmptyString()]
    [string]$Text
  )
  $plain = [regex]::Replace($Text, '\[([^\]]+)\]\([^)]*\)', '$1')
  return $plain.Replace('`', '')
}

# True if a value is an integer type (JSON numbers are read as Int32 or Int64)
function Test-ConfigInteger {
  param([Parameter()][AllowNull()][object]$Value)
  return ($Value -is [int] -or $Value -is [long] -or $Value -is [int16] -or $Value -is [byte])
}

# Checks a configuration against the schema. Returns one Spanish message per problem (none if it is valid). It does
# not print anything, so that the caller decides how to report them
function Test-ConfigSchema {
  param(
    [Parameter(Mandatory = $true)]
    [System.Collections.IDictionary]$Config
  )

  $problems = New-Object System.Collections.Generic.List[string]
  foreach ($entry in @(Get-ConfigSchema)) {
    $name = $entry.Name
    if (-not $Config.Contains($name)) {
      $problems.Add("Falta la clave '$name'.")
      continue
    }
    $value = $Config[$name]
    switch ($entry.Type) {
      'Boolean' {
        if ($value -isnot [bool]) { $problems.Add("La clave '$name' debe ser true o false.") }
      }
      'String' {
        if ($value -isnot [string]) { $problems.Add("La clave '$name' debe ser un texto.") }
      }
      'Integer' {
        if (-not (Test-ConfigInteger $value)) {
          $problems.Add("La clave '$name' debe ser un número entero.")
        }
        elseif ($null -ne $entry.Minimum -and $value -lt $entry.Minimum) {
          $problems.Add("La clave '$name' debe ser un número entero igual o mayor que $($entry.Minimum) (valor actual: $value).")
        }
      }
      'StringList' {
        if ($value -isnot [System.Array]) {
          $problems.Add("La clave '$name' debe ser una lista de textos, por ejemplo [`"cuenta`"] (vacía: []).")
        }
        elseif (@($value | Where-Object { $_ -isnot [string] -or [string]::IsNullOrWhiteSpace($_) }).Count -gt 0) {
          $problems.Add("La clave '$name' solo puede contener textos no vacíos.")
        }
      }
      'AutoBoolean' {
        if (-not ($value -is [bool] -or ($value -is [string] -and $value -eq 'auto'))) {
          $problems.Add("La clave '$name' debe ser true, false o `"auto`".")
        }
      }
      'Delimiter' {
        $valid = $value -is [string] -and ($value -eq 'auto' -or ($value.Length -eq 1 -and $value -notmatch '["\r\n]'))
        if (-not $valid) {
          $problems.Add("La clave '$name' debe ser `"auto`" o un único carácter distinto de comillas dobles y saltos de línea.")
        }
      }
      'ScriptsEnabled' {
        if ($value -isnot [System.Collections.IDictionary]) { $problems.Add("La clave '$name' debe ser un objeto con los perfiles.") }
      }
      'PolicyExceptions' {
        foreach ($problem in @(Test-PolicyExceptionsValue -Value $value -Name $name)) { $problems.Add($problem) }
      }
      default {
        $problems.Add("La clave '$name' tiene un tipo desconocido en el esquema: '$($entry.Type)'.")
      }
    }
  }
  return $problems.ToArray()
}

# Checks the value of PolicyExceptions: { "<profile>": { "<policy>": { Justification, ApprovedBy, Date, Value } } }.
# Justification (non-empty text) and Date (yyyy-MM-dd) are required, ApprovedBy is optional text, Value is optional
# but cannot be null (without it the policy is a justified exception), and any other field is an error, so that a
# misspelt "Value" never turns an alternative value into a skipped policy
function Test-PolicyExceptionsValue {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value,
    [Parameter()]
    [string]$Name = 'PolicyExceptions'
  )

  $problems = New-Object System.Collections.Generic.List[string]
  if ($Value -isnot [System.Collections.IDictionary]) {
    $problems.Add("La clave '$Name' debe ser un objeto con los perfiles (vacío: {}).")
    return $problems.ToArray()
  }
  $allowedFields = @('Justification', 'ApprovedBy', 'Date', 'Value')
  foreach ($profileName in @($Value.Keys)) {
    $policies = $Value[$profileName]
    if ($policies -isnot [System.Collections.IDictionary]) {
      $problems.Add("$Name > ${profileName}: debe ser un objeto con las políticas.")
      continue
    }
    foreach ($policyName in @($policies.Keys)) {
      $where = "$Name > $profileName > $policyName"
      $exception = $policies[$policyName]
      if ($exception -isnot [System.Collections.IDictionary]) {
        $problems.Add("${where}: debe ser un objeto con Justification, ApprovedBy, Date y, opcionalmente, Value.")
        continue
      }
      foreach ($field in @($exception.Keys)) {
        if ($allowedFields -notcontains $field) {
          $problems.Add("${where}: el campo '$field' es desconocido (se admiten $($allowedFields -join ', ')).")
        }
      }
      $justification = $exception['Justification']
      if ($justification -isnot [string] -or [string]::IsNullOrWhiteSpace($justification)) {
        $problems.Add("${where}: 'Justification' es obligatorio y debe ser un texto no vacío.")
      }
      if ($exception.Contains('ApprovedBy') -and $exception['ApprovedBy'] -isnot [string]) {
        $problems.Add("${where}: 'ApprovedBy' debe ser un texto.")
      }
      $date = $exception['Date']
      $parsedDate = [datetime]::MinValue
      # A JSON reader that converts dates returns a DateTime, which is also a valid date
      if ($date -is [datetime]) { $date = $date.ToString('yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture) }
      if ($date -isnot [string] -or -not [datetime]::TryParseExact($date, 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$parsedDate)) {
        $problems.Add("${where}: 'Date' es obligatorio y debe ser una fecha con el formato AAAA-MM-DD.")
      }
      if ($exception.Contains('Value') -and $null -eq $exception['Value']) {
        $problems.Add("${where}: 'Value' no puede ser null. Para una excepción sin valor alternativo, elimina el campo.")
      }
    }
  }
  return $problems.ToArray()
}

# Text of a default value in the README table, the same in every version of PowerShell and regional settings
function Format-ConfigDefaultText {
  param(
    [Parameter(Mandatory = $true)]
    [object]$Entry
  )
  if ($Entry.DefaultText) { return $Entry.DefaultText }
  $value = $Entry.Default
  if ($value -is [bool]) { return $(if ($value) { '`true`' } else { '`false`' }) }
  if ($value -is [string]) { return ('`"' + $value + '"`') }
  if ($value -is [System.Collections.IDictionary]) { return '`{}`' }
  if ($value -is [System.Array]) { return '`[]`' }
  if ($value -is [System.IFormattable]) { return ('`' + $value.ToString($null, [System.Globalization.CultureInfo]::InvariantCulture) + '`') }
  return ('`' + "$value" + '`')
}

# Markdown table of the configuration keys for the README (between the markers <!-- config-table:start --> and
# <!-- config-table:end -->). Lines end with LF; tools/Update-ConfigTable.ps1 writes them with the line ending of the
# README
function Get-ConfigTableMarkdown {
  $lines = New-Object System.Collections.Generic.List[string]
  $lines.Add('| Clave | Por defecto | Descripción |')
  $lines.Add('|---|---|---|')
  foreach ($entry in @(Get-ConfigSchema)) {
    $cells = @(('`' + $entry.Name + '`'), (Format-ConfigDefaultText -Entry $entry), $entry.Description) | ForEach-Object { $_.Replace('|', '\|') }
    $lines.Add('| ' + ($cells -join ' | ') + ' |')
  }
  return (($lines -join "`n") + "`n")
}
