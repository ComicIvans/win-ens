###############################################################################
# Policy.UserRegistry.ps1
# Execution of per-user registry (HKCU) policies
###############################################################################

# True if a hive file exists, or if it cannot be checked because access is denied
function Test-UserHiveFile {
  param(
    [Parameter()]
    [AllowNull()]
    [string]$Path
  )
  if (-not $Path) { return $false }
  try {
    $null = [System.IO.File]::GetAttributes($Path)
    return $true
  }
  catch [System.UnauthorizedAccessException] {
    return $true
  }
  catch {
    return $false
  }
}

# Returns the user profiles whose registry receives the HKCU policies: every user profile (S-1-5-21-...) and the
# Default profile, which is the template copied to the users that sign in for the first time
function Get-UserRegistryTarget {
  $profileList = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList'
  $loaded = @([Microsoft.Win32.Registry]::Users.GetSubKeyNames())
  $targets = New-Object System.Collections.Generic.List[object]

  foreach ($key in @(Get-ChildItem -LiteralPath $profileList -ErrorAction Stop)) {
    $sid = $key.PSChildName
    if ($sid -notmatch '\AS-1-5-21-\d+-\d+-\d+-\d+\z') { continue }
    # Read through Get-PropertyValue: under StrictMode, reading a property of $null (missing value) throws
    $imagePath = Get-PropertyValue (Get-ItemProperty -LiteralPath $key.PSPath -Name ProfileImagePath -ErrorAction SilentlyContinue) 'ProfileImagePath'
    $hivePath = if ($imagePath) { Join-Path ([Environment]::ExpandEnvironmentVariables("$imagePath")) 'NTUSER.DAT' } else { $null }
    $isLoaded = $loaded -contains $sid
    # Profile entries without a hive (deleted profiles) are ignored. A hive that cannot be accessed is kept: loading it
    # will fail and the profile will be reported as not compliant
    if (-not $isLoaded -and -not (Test-UserHiveFile -Path $hivePath)) { continue }
    $label = $sid
    try { $label = (New-Object System.Security.Principal.SecurityIdentifier $sid).Translate([System.Security.Principal.NTAccount]).Value } catch { $label = $sid }
    $targets.Add([PSCustomObject]@{ Id = $sid; Label = $label; Loaded = $isLoaded; HivePath = $hivePath })
  }

  $defaultPath = Get-PropertyValue (Get-ItemProperty -LiteralPath $profileList -Name Default -ErrorAction SilentlyContinue) 'Default'
  if ($defaultPath) {
    $defaultHive = Join-Path ([Environment]::ExpandEnvironmentVariables("$defaultPath")) 'NTUSER.DAT'
    if (Test-UserHiveFile -Path $defaultHive) {
      $targets.Add([PSCustomObject]@{ Id = 'Default'; Label = 'Perfil predeterminado (Default)'; Loaded = $false; HivePath = $defaultHive })
    }
  }
  return , $targets.ToArray()
}

# Unloads a hive mounted by the tool under HKEY_USERS. The .NET handles must be released first
function Dismount-UserHive {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Name
  )
  # reg.exe writes to stderr on failure: with 'Stop', Windows PowerShell would throw instead of retrying
  $ErrorActionPreference = 'Continue'
  for ($i = 0; $i -lt 5; $i++) {
    [GC]::Collect()
    [GC]::WaitForPendingFinalizers()
    $null = & reg.exe unload "HKU\$Name" 2>&1
    if ($LASTEXITCODE -eq 0) { return }
    Start-Sleep -Milliseconds 300
  }
  Show-Warning "No se ha podido descargar el registro montado en HKEY_USERS\$Name. Se intentará de nuevo en la próxima ejecución." -NoConsole
}

# Unloads the hives left mounted by a previous execution that was interrupted
function Clear-StaleUserHiveMount {
  foreach ($name in @([Microsoft.Win32.Registry]::Users.GetSubKeyNames() | Where-Object { $_ -like 'WINENS_*' })) {
    Dismount-UserHive -Name $name
  }
}

# Runs $ScriptBlock with the name of the subkey of HKEY_USERS where the hive of the target is available. A hive that
# is not loaded (user not signed in, Default profile) is loaded temporarily and always unloaded afterwards
function Invoke-WithUserHive {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$Target,
    [Parameter(Mandatory = $true)]
    [scriptblock]$ScriptBlock
  )

  if ($Target.Loaded) {
    return (& $ScriptBlock $Target.Id)
  }

  $mount = 'WINENS_' + [guid]::NewGuid().ToString('N')
  $previousPreference = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  $output = & reg.exe load "HKU\$mount" "$($Target.HivePath)" 2>&1
  if ($LASTEXITCODE -ne 0) {
    $detail = (@($output | ForEach-Object { "$_".Trim() } | Where-Object { $_ -and $_ -ne 'System.Management.Automation.RemoteException' }) -join ' ')
    throw "No se ha podido cargar el registro de '$($Target.Label)': $detail"
  }
  $ErrorActionPreference = $previousPreference
  try {
    return (& $ScriptBlock $mount)
  }
  finally {
    Dismount-UserHive -Name $mount
  }
}

# Reads a value from a hive mounted under HKEY_USERS. Returns an object (Value, Exists, Kind, MissingKeys), so that lists
# are not unrolled. MissingKeys holds the keys of the policy path that do not exist in this profile, as HKCU:\ paths
# (outermost first): applying the policy creates them and restoring removes them again if they are left empty
function Get-UserRegistryValue {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Root,
    [Parameter(Mandatory = $true)]
    [string]$SubKey,
    [Parameter(Mandatory = $true)]
    [string]$Property
  )
  $key = [Microsoft.Win32.Registry]::Users.OpenSubKey("$Root\$SubKey", $false)
  if ($null -eq $key) {
    # The root of the mounted hive always exists: only the keys below it can be missing
    $missing = Get-RegistryMissingSubKey -BaseKey ([Microsoft.Win32.Registry]::Users) -SubKey "$Root\$SubKey"
    $missingKeys = @($missing | Where-Object { $_.Length -gt $Root.Length + 1 } | ForEach-Object { "HKCU:\$($_.Substring($Root.Length + 1))" })
    return [PSCustomObject]@{ Value = $null; Exists = $false; Kind = $null; MissingKeys = $missingKeys }
  }
  try {
    if (@($key.GetValueNames()) -notcontains $Property) {
      return [PSCustomObject]@{ Value = $null; Exists = $false; Kind = $null; MissingKeys = @() }
    }
    $kind = $key.GetValueKind($Property).ToString()
    $value = ConvertFrom-RegistryData -Data ($key.GetValue($Property, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)) -Kind $kind
    return [PSCustomObject]@{ Value = $value; Exists = $true; Kind = $kind; MissingKeys = @() }
  }
  finally {
    $key.Dispose()
  }
}

# Writes (or removes, if $Value is $null) a value in a hive mounted under HKEY_USERS. When removing, the keys in
# $RemoveKeys (HKCU:\ paths created by the tool when it applied the policy) are removed too if they are left empty
function Set-UserRegistryValue {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Root,
    [Parameter(Mandatory = $true)]
    [string]$SubKey,
    [Parameter(Mandatory = $true)]
    [string]$Property,
    [Parameter()]
    [AllowNull()]
    [object]$Value,
    [Parameter(Mandatory = $true)]
    [string]$ValueKind,
    [Parameter()]
    [AllowNull()]
    [AllowEmptyCollection()]
    [string[]]$RemoveKeys
  )

  if ($null -eq $Value) {
    $key = [Microsoft.Win32.Registry]::Users.OpenSubKey("$Root\$SubKey", $true)
    if ($null -ne $key) {
      try { $key.DeleteValue($Property, $false) } finally { $key.Dispose() }
    }
    $subKeys = @(foreach ($k in @($RemoveKeys | Where-Object { $_ })) {
        if (Test-RegistryKeyAncestor -Key $k -Path "HKCU:\$SubKey") { "$Root\$((ConvertTo-NormalizedRegistryPath $k) -replace '^HKCU:\\', '')" }
      })
    if ($subKeys.Count -gt 0) {
      Remove-RegistryEmptySubKey -BaseKey ([Microsoft.Win32.Registry]::Users) -SubKeys $subKeys
    }
    return
  }

  $data = ConvertTo-RegistryData -Value $Value -ValueKind $ValueKind
  $key = [Microsoft.Win32.Registry]::Users.CreateSubKey("$Root\$SubKey")
  try {
    $key.SetValue($Property, $data, [Microsoft.Win32.RegistryValueKind]$ValueKind)
  }
  finally {
    $key.Dispose()
  }
}

# Converts the backup of a per-user registry policy into an ordered dictionary (profile id -> value), or, with
# -Detailed, profile id -> @{ Value; Exists; Kind; CreatedKeys }. Three formats are read:
# - format 3: @{ WinEnsBackupEntry = 3; Format = 'PerUser'; Path; Property; Profiles = @{ <id> = @{ Value; Exists;
#   Kind; CreatedKeys } } }
# - 2.x per-user: @{ Format = 'PerUser'; Profiles = @{ <id> = <value> } }
# - backups taken before per-user support hold a single value read from the HKCU of the user that ran the tool: it is
#   restored only there
# Values of the older formats have the kind of the policy and no created keys
function ConvertFrom-UserRegistryBackup {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value,
    [Parameter(Mandatory = $true)]
    [string]$ValueKind,
    [Parameter()]
    [switch]$Detailed
  )

  $toEntry = {
    param($v)
    [PSCustomObject]@{ Value = $v; Exists = ($null -ne $v); Kind = $ValueKind; CreatedKeys = @() }
  }

  $map = [ordered]@{}
  $isPerUser = ($Value -is [System.Collections.IDictionary] -or $Value -is [PSCustomObject]) -and "$(Get-PropertyValue $Value 'Format')" -eq 'PerUser'
  if (-not $isPerUser) {
    if (-not (Test-RegistryBackupValue -Value $Value -ValueKind $ValueKind)) {
      throw "El valor de la copia de respaldo no es válido para un valor de registro de tipo '$ValueKind'."
    }
    $id = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    if ($Detailed) { $map[$id] = & $toEntry $Value } else { $map[$id] = $Value }
    return $map
  }

  $isEntry = "$(Get-PropertyValue $Value 'WinEnsBackupEntry')" -eq '3'
  $entryPath = "$(Get-PropertyValue $Value 'Path')"
  if ($isEntry -and (-not $entryPath -or -not "$(Get-PropertyValue $Value 'Property')")) {
    throw "La copia de respaldo no indica la ruta o la propiedad del registro."
  }

  $values = Get-PropertyValue $Value 'Profiles'
  $pairs = @(
    if ($values -is [System.Collections.IDictionary]) { $values.Keys | ForEach-Object { [PSCustomObject]@{ Name = $_; Value = $values[$_] } } }
    elseif ($null -ne $values) { $values.PSObject.Properties | ForEach-Object { [PSCustomObject]@{ Name = $_.Name; Value = $_.Value } } }
  )
  foreach ($pair in $pairs) {
    if ("$($pair.Name)" -ne 'Default' -and "$($pair.Name)" -notmatch '\AS-1-5-21-\d+-\d+-\d+-\d+\z') {
      throw "La copia de respaldo contiene un perfil de usuario no válido: '$($pair.Name)'."
    }
    if ($isEntry) {
      if ($pair.Value -isnot [System.Collections.IDictionary] -and $pair.Value -isnot [PSCustomObject]) {
        throw "La copia de respaldo para '$($pair.Name)' no tiene el formato esperado."
      }
      $entry = ConvertFrom-RegistryEntryValue -Entry $pair.Value -Path $entryPath -Context "$($pair.Name)"
    }
    else {
      if (-not (Test-RegistryBackupValue -Value $pair.Value -ValueKind $ValueKind)) {
        throw "El valor de la copia de respaldo para '$($pair.Name)' no es válido para un valor de registro de tipo '$ValueKind'."
      }
      $entry = & $toEntry $pair.Value
    }
    if ($Detailed) { $map["$($pair.Name)"] = $entry } else { $map["$($pair.Name)"] = $entry.Value }
  }
  return $map
}

# Text shown in the "Current" column: the common value, or the value of each profile when they differ. A value with a
# kind other than the declared one shows its kind, so that it does not look compliant
function Format-UserRegistryValue {
  param(
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$PolicyMeta
  )
  $kinds = Get-PropertyValue $PolicyMeta 'UserKinds'
  $show = {
    param($id)
    $v = $PolicyMeta.UserValues[$id]
    $k = if ($null -ne $kinds) { $kinds[$id] } else { $null }
    if ($null -ne $v -and -not (Test-RegistryValueKindMatch -PolicyMeta $PolicyMeta -Kind $k)) { Format-RegistryKindMismatch -Value $v -Kind $k -ExpectedKind $PolicyMeta.ValueKind }
    elseif ($null -eq $v) { '(sin definir)' } elseif ($v -is [System.Array]) { $v -join ',' } else { "$v" }
  }
  $texts = @(foreach ($t in $PolicyMeta.UserTargets) {
      if ($PolicyMeta.UserErrors.Contains($t.Id)) { "$($t.Label): no se ha podido leer" }
      else { "$($t.Label): $(& $show $t.Id)" }
    })
  $distinct = @(@($PolicyMeta.UserValues.Keys) | ForEach-Object { & $show $_ } | Sort-Object -Unique)
  if ($PolicyMeta.UserErrors.Count -eq 0 -and $distinct.Count -eq 1) {
    $firstId = @($PolicyMeta.UserValues.Keys)[0]
    $k = if ($null -ne $kinds) { $kinds[$firstId] } else { $null }
    $common = $PolicyMeta.UserValues[$firstId]
    if ($null -ne $common -and -not (Test-RegistryValueKindMatch -PolicyMeta $PolicyMeta -Kind $k)) { return $distinct[0] }
    return , $common
  }
  return , $texts
}


# Handles registry policies under HKCU: they are applied to the registry of every user profile and of the Default
# profile, not only to the administrator that runs the tool
function Invoke-UserRegistryPolicy {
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

  $subKey = (ConvertTo-NormalizedRegistryPath $PolicyMeta.Path) -replace '^HKCU:\\', ''
  $property = $PolicyMeta.Property
  $valueKind = $PolicyMeta.ValueKind
  $prefix = "[$GroupName] [$($PolicyInfo.Name)]"

  # True if the value of a profile complies with the policy, kind included
  $profileComplies = {
    param($id)
    $kinds = Get-PropertyValue $PolicyMeta 'UserKinds'
    $kind = if ($null -ne $kinds) { $kinds[$id] } else { $null }
    [bool](Test-PolicyCompliance -PolicyMeta $PolicyMeta -Value $PolicyMeta.UserValues[$id]) -and (Test-RegistryValueKindMatch -PolicyMeta $PolicyMeta -Kind $kind)
  }

  # Profiles (by id) whose value differs from the backup and must be restored. Profiles that no longer exist or whose
  # registry cannot be loaded are left out: retrying would not help and they are reported as a manual action.
  # $Map is the detailed map of ConvertFrom-UserRegistryBackup
  $getRestorePending = {
    param($Map)
    $kinds = Get-PropertyValue $PolicyMeta 'UserKinds'
    @(foreach ($id in $Map.Keys) {
        $target = @($PolicyMeta.UserTargets | Where-Object { $_.Id -eq $id })
        if ($target.Count -eq 0 -or $PolicyMeta.UserErrors.Contains($id)) { continue }
        $kind = if ($null -ne $kinds) { $kinds[$id] } else { $null }
        if (-not (Test-RegistryEntryMatch -PolicyMeta $PolicyMeta -CurrentValue $PolicyMeta.UserValues[$id] -CurrentKind $kind -Entry $Map[$id])) { $id }
      })
  }

  # Reports the profiles of the backup that cannot be restored (they no longer exist or their registry cannot be loaded)
  $reportRestoreUnavailable = {
    param($Map)
    $missing = @()
    $unloadable = @()
    foreach ($id in $Map.Keys) {
      $target = @($PolicyMeta.UserTargets | Where-Object { $_.Id -eq $id })
      if ($target.Count -eq 0) {
        Show-Warning "$prefix El perfil de usuario '$id' ya no existe en este equipo, por lo que no se restaurará."
        $missing += $id
      }
      elseif ($PolicyMeta.UserErrors.Contains($id)) {
        $unloadable += $target[0].Label
      }
    }
    $reasons = @()
    if ($missing.Count -gt 0) { $reasons += "los perfiles de usuario $($missing -join ', ') ya no existen en este equipo" }
    if ($unloadable.Count -gt 0) { $reasons += "no se ha podido cargar el registro de $($unloadable -join ', ') (vuelve a restaurar cuando esos perfiles no estén en uso)" }
    if ($reasons.Count -gt 0) {
      Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason "No se ha restaurado en todos los perfiles: $($reasons -join '; ')."
    }
  }

  # Profiles (by id) that do not comply and can be changed: only the ones saved in the backup are changed.
  # Throws if the backup is not valid, so that nothing is reported as adjusted without having been changed
  $getSetPending = {
    $allowed = $null
    if ($Backup.Contains($PolicyInfo.Name)) {
      try { $allowed = @((ConvertFrom-UserRegistryBackup -Value $Backup[$PolicyInfo.Name] -ValueKind $valueKind).Keys) }
      catch { if (Test-WinEnsExit $_) { throw }; throw "La copia de respaldo de la política no es válida, por lo que no se ajustará: $_" }
    }
    @(foreach ($id in $PolicyMeta.UserValues.Keys) {
        if ($null -ne $allowed -and $allowed -notcontains $id) { continue }
        if (-not (& $profileComplies $id)) { $id }
      })
  }

  switch ($Action) {
    "Initialize" {
      try {
        $targets = Get-UserRegistryTarget
        # Checks that the policy is well defined before reading any hive
        $null = Test-PolicyCompliance -PolicyMeta $PolicyMeta -Value $null
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Exit-WithError "$prefix $_"
        return
      }

      $values = [ordered]@{}
      $kinds = [ordered]@{}
      $missingKeys = [ordered]@{}
      $errors = [ordered]@{}
      foreach ($target in $targets) {
        try {
          $read = Invoke-WithUserHive -Target $target -ScriptBlock { param($root) Get-UserRegistryValue -Root $root -SubKey $subKey -Property $property }
          # Assigned in two steps: Get-PropertyValue keeps a list of one element as a list
          $value = Get-PropertyValue $read 'Value'
          $values[$target.Id] = $value
          $exists = [bool](Get-PropertyValue $read 'Exists' -Default ($null -ne $value))
          $kinds[$target.Id] = if ($exists) { Get-PropertyValue $read 'Kind' } else { $null }
          $keys = Get-PropertyValue $read 'MissingKeys'
          $missingKeys[$target.Id] = [string[]]@($keys | Where-Object { $_ })
        }
        catch {
          if (Test-WinEnsExit $_) { throw }
          $errors[$target.Id] = "$_"
          Show-Warning "$prefix $_" -NoConsole
        }
      }

      $PolicyMeta | Add-Member -NotePropertyName UserTargets -NotePropertyValue $targets -Force
      $PolicyMeta | Add-Member -NotePropertyName UserValues -NotePropertyValue $values -Force
      $PolicyMeta | Add-Member -NotePropertyName UserKinds -NotePropertyValue $kinds -Force
      $PolicyMeta | Add-Member -NotePropertyName UserMissingKeys -NotePropertyValue $missingKeys -Force
      $PolicyMeta | Add-Member -NotePropertyName UserErrors -NotePropertyValue $errors -Force

      # A profile whose registry cannot be read does not comply
      $allComply = $true
      foreach ($id in $values.Keys) {
        if (-not (& $profileComplies $id)) { $allComply = $false }
      }
      $PolicyMeta.IsValid = $allComply -and $errors.Count -eq 0
      $PolicyMeta.CurrentValue = Format-UserRegistryValue -PolicyMeta $PolicyMeta
      $PolicyMeta.Initialized = $true
    }
    "Test" {
      Show-TableRow -PolicyName "$($PolicyMeta.Description)" -ExpectedValue $PolicyMeta.ExpectedValue -CurrentValue $PolicyMeta.CurrentValue -ValidValue:$PolicyMeta.IsValid -PolicyMeta $PolicyMeta
    }
    "Backup" {
      Show-Info -Message "$prefix Creando copia de respaldo..." -NoConsole
      # Format 3: per profile, the value, whether it existed, its kind and the keys that applying the policy creates
      $kinds = Get-PropertyValue $PolicyMeta 'UserKinds'
      $missing = Get-PropertyValue $PolicyMeta 'UserMissingKeys'
      $profiles = [ordered]@{}
      foreach ($id in $PolicyMeta.UserValues.Keys) {
        $value = $PolicyMeta.UserValues[$id]
        $exists = $null -ne $value
        $kind = if ($exists -and $null -ne $kinds -and $kinds[$id]) { "$($kinds[$id])" } else { $valueKind }
        # Assigned in each branch: assigning the result of an 'if' would unroll the list
        $createdKeys = [string[]]@()
        if ($null -ne $missing -and $null -ne $missing[$id]) { $createdKeys = [string[]]@($missing[$id]) }
        $profiles[$id] = [ordered]@{ Value = $value; Exists = $exists; Kind = $kind; CreatedKeys = $createdKeys }
      }
      $Backup[$PolicyInfo.Name] = [ordered]@{
        WinEnsBackupEntry = 3
        Format            = 'PerUser'
        Path              = $PolicyMeta.Path
        Property          = $PolicyMeta.Property
        Profiles          = $profiles
      }
      Save-Backup -GroupName $GroupName -PolicyName $PolicyInfo.Name
    }
    "Set" {
      if ($PolicyMeta.IsValid) {
        Show-Info -Message "$prefix La política ya cumplía con el perfil."
        return
      }
      Show-Info -Message "$prefix Ajustando política en los perfiles de usuario..." -NoConsole
      try {
        $setPending = @(& $getSetPending)
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Exit-WithError "$prefix $_"
        return
      }
      $failures = @()
      foreach ($id in $setPending) {
        $target = @($PolicyMeta.UserTargets | Where-Object { $_.Id -eq $id })[0]
        try {
          $targetValue = Get-RegistryPolicyTargetValue -PolicyMeta $PolicyMeta -CurrentValue $PolicyMeta.UserValues[$id]
          $null = Invoke-WithUserHive -Target $target -ScriptBlock { param($root) Set-UserRegistryValue -Root $root -SubKey $subKey -Property $property -Value $targetValue -ValueKind $valueKind }
        }
        catch {
          if (Test-WinEnsExit $_) { throw }
          $failures += "$($target.Label): $_"
        }
      }
      if ($failures.Count -gt 0) {
        Exit-WithError "$prefix No se ha podido ajustar la política en: $($failures -join '; ')"
        return
      }
      Show-Success "$prefix Política ajustada correctamente."
    }
    "Restore" {
      try {
        $map = ConvertFrom-UserRegistryBackup -Value $Backup[$PolicyInfo.Name] -ValueKind $valueKind -Detailed
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        Exit-WithError "$prefix No se ha podido restaurar la copia de respaldo: $_"
        return
      }
      if (-not (Test-RegistryBackupDefinition -Entry $Backup[$PolicyInfo.Name] -PolicyMeta $PolicyMeta)) {
        $reason = Get-RegistryDefinitionChangedReason
        Show-Warning -Message "$prefix $reason"
        Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason $reason
        return
      }
      & $reportRestoreUnavailable $map
      $pending = @(& $getRestorePending $map)
      if ($pending.Count -eq 0) {
        Show-Info -Message "$prefix La política ya tenía el valor original. No se realizará ninguna acción."
        return
      }
      Show-Info -Message "$prefix Restaurando copia de respaldo..." -NoConsole
      Register-AppliedChange
      $failures = @()
      foreach ($id in $pending) {
        $target = @($PolicyMeta.UserTargets | Where-Object { $_.Id -eq $id })[0]
        $entry = $map[$id]
        $removeKeys = [string[]]@()
        if (-not $entry.Exists) { $removeKeys = [string[]]@($entry.CreatedKeys) }
        try {
          $null = Invoke-WithUserHive -Target $target -ScriptBlock { param($root) Set-UserRegistryValue -Root $root -SubKey $subKey -Property $property -Value $entry.Value -ValueKind $entry.Kind -RemoveKeys $removeKeys }
        }
        catch {
          if (Test-WinEnsExit $_) { throw }
          $failures += "$($target.Label): $_"
        }
      }
      if ($failures.Count -gt 0) {
        Exit-WithError "$prefix No se ha podido restaurar la copia de respaldo en: $($failures -join '; ')"
        return
      }
      Show-Success "$prefix Copia de respaldo restaurada."
    }
    "RestorePending" {
      try {
        $map = ConvertFrom-UserRegistryBackup -Value $Backup[$PolicyInfo.Name] -ValueKind $valueKind -Detailed
      }
      catch {
        if (Test-WinEnsExit $_) { throw }
        # The restore reports the error
        Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $true
        return
      }
      if (-not (Test-RegistryBackupDefinition -Entry $Backup[$PolicyInfo.Name] -PolicyMeta $PolicyMeta)) {
        $reason = Get-RegistryDefinitionChangedReason
        Show-Warning -Message "$prefix $reason"
        Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending $true -Unavailable -Reason $reason
        return
      }
      & $reportRestoreUnavailable $map
      Set-PolicyRestorePending -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Pending (@(& $getRestorePending $map).Count -gt 0)
    }
    "Assert" {
      Invoke-UserRegistryPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Initialize"
      switch (Get-PropertyValue $script:Info 'Action') {
        "Set" {
          if ($PolicyMeta.IsValid) { return }
          try {
            $setPending = @(& $getSetPending)
          }
          catch {
            if (Test-WinEnsExit $_) { throw }
            Exit-WithError "$prefix $_"
            return
          }
          if ($setPending.Count -gt 0) {
            $script:AnyPolicyNotValidated = $true
            Show-Warning -Message "$prefix La política se encuentra desajustada. Reintentando..."
            Invoke-UserRegistryPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Set"
          }
          elseif ($PolicyMeta.UserErrors.Count -gt 0) {
            # Retrying would not help: the hive is in use or damaged
            $labels = @($PolicyMeta.UserTargets | Where-Object { $PolicyMeta.UserErrors.Contains($_.Id) } | ForEach-Object { $_.Label })
            Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason "No se ha podido cargar el registro de: $($labels -join ', '). Vuelve a aplicar el perfil cuando esos perfiles de usuario no estén en uso."
          }
          else {
            # Profiles that do not comply and were not saved in the backup (for example, their registry could not be
            # loaded when the backup was taken, or they were created during the execution) are never changed
            $labels = @($PolicyMeta.UserTargets | Where-Object {
                $PolicyMeta.UserValues.Contains($_.Id) -and -not (& $profileComplies $_.Id)
              } | ForEach-Object { $_.Label })
            Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason "La política no se ha ajustado en: $($labels -join ', '), porque esos perfiles no figuraban en la copia de respaldo. Vuelve a aplicar el perfil."
          }
        }
        "Restore" {
          # A backup taken for another definition was already reported by the restore: retrying would not help
          try {
            $map = ConvertFrom-UserRegistryBackup -Value $Backup[$PolicyInfo.Name] -ValueKind $valueKind -Detailed
          }
          catch {
            if (Test-WinEnsExit $_) { throw }
            Exit-WithError "$prefix No se ha podido restaurar la copia de respaldo: $_"
            return
          }
          if (-not (Test-RegistryBackupDefinition -Entry $Backup[$PolicyInfo.Name] -PolicyMeta $PolicyMeta)) { return }
          if (@(& $getRestorePending $map).Count -gt 0) {
            $script:AnyPolicyNotValidated = $true
            Show-Warning -Message "$prefix La política no tiene el valor original. Reintentando..."
            Invoke-UserRegistryPolicy -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $Backup -Action "Restore"
          }
        }
      }
    }
  }
}
