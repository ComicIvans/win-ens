###############################################################################
# Config.ps1
# Functions for script configuration. The configuration lives in $script:Config
# (an ordered dictionary, declared by Reset-WinEnsState)
###############################################################################

# Path of a configuration file, relative to the root folder of the tool
function Get-ConfigFilePath {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ConfigFile
  )
  return (Join-Path (Get-WinEnsRoot) $ConfigFile)
}

# Function to initialize the configuration either from an existing file or by creating a new one
function Initialize-Configuration {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ConfigFile
  )

  # Build the path to the configuration file relative to the project root
  $configFilePath = Get-ConfigFilePath -ConfigFile $ConfigFile
  $configIsNew = $false

  # A local version is created to save or compare with the loaded one
  $localConfig = Get-LocalConfig -PrintAndLog

  if (Test-Path $configFilePath) {
    Show-Info "Cargando archivo de configuración..." -NoConsole
    try {
      # UTF-8 is read explicitly, so that texts with accents saved without BOM are also read correctly in Windows PowerShell 5.1
      $loadedFile = Get-Content -Path $configFilePath -Raw -Encoding UTF8 | ConvertFrom-Json
      $loadedFile = ConvertTo-HashtableRecursive -Object $loadedFile -Ordered
      $script:Config = Get-LocalConfig
      # Change all keys in the global config to match the loaded file
      foreach ($key in $loadedFile.Keys) {
        if ($script:Config.Keys -contains $key) {
          $value = $loadedFile[$key]
          # PowerShell 7 reads the integers of a JSON file as Int64; the template uses Int32
          if ($script:Config[$key] -is [int] -and $value -is [long] -and $value -ge [int]::MinValue -and $value -le [int]::MaxValue) {
            $value = [int]$value
          }
          $script:Config[$key] = $value
        }
        else {
          # It is kept in the file (it may be a misspelt key whose value the user wants to keep), but not used
          Show-Warning "La clave '$key' del archivo de configuración es desconocida, por lo que no se tendrá en cuenta. Revisa si está mal escrita."
        }
      }
      Show-Info "Comprobando estructura del archivo de configuración..." -NoConsole
      # Every key is checked against the schema (type, limits and the rules of PolicyExceptions); all the problems are
      # logged and shown together, so that they can be fixed at once
      $configProblems = @(Test-ConfigSchema -Config $script:Config)
      if ($configProblems.Count -gt 0) {
        foreach ($problem in $configProblems) { Show-Warning $problem -NoConsole }
        Exit-WithError "El archivo de configuración '$ConfigFile' no tiene la estructura correcta: $($configProblems -join ' ')"
      }
      $script:Config['PolicyExceptions'] = ConvertTo-PolicyExceptionsNormalized -PolicyExceptions $script:Config['PolicyExceptions']
      $newKeys = @(@($script:Config.Keys) | Where-Object { -not (@($loadedFile.Keys) -contains $_) })
      if ($newKeys.Count -gt 0) {
        Show-Info "Añadiendo nuevas claves al archivo de configuración: $($newKeys -join ', ')"
      }

      # Profiles that the file does not have yet (a profile added by a new version of the tool) are added with all
      # their policies enabled. The groups and policies of the profiles that are already in the file are never changed
      $loadedScripts = $script:Config['ScriptsEnabled']
      $localScripts = $localConfig['ScriptsEnabled']
      if ($loadedScripts -is [System.Collections.IDictionary] -and $localScripts -is [System.Collections.IDictionary]) {
        $newProfiles = @(@($localScripts.Keys) | Where-Object { -not $loadedScripts.Contains($_) })
        foreach ($newProfile in $newProfiles) {
          $loadedScripts[$newProfile] = $localScripts[$newProfile]
        }
        if ($newProfiles.Count -gt 0) {
          Show-Info "Añadiendo nuevos perfiles al archivo de configuración: $($newProfiles -join ', ')"
        }
      }

      # Order all keys alphabetically at every level inside ScriptsEnabled, preserving true/false values
      if ($script:Config['ScriptsEnabled']) {
        $sortedScripts = [ordered]@{}
        foreach ($prof in ($script:Config['ScriptsEnabled'].Keys | Sort-Object)) {
          $groups = $script:Config['ScriptsEnabled'][$prof]
          # A whole profile or group set to true/false (or any other non-object value) is kept as it is: only objects
          # are sorted
          if ($groups -isnot [System.Collections.IDictionary]) {
            $sortedScripts[$prof] = $groups
            continue
          }
          $sortedGroups = [ordered]@{}
          foreach ($group in ($groups.Keys | Sort-Object)) {
            $policies = $groups[$group]
            if ($policies -isnot [System.Collections.IDictionary]) {
              $sortedGroups[$group] = $policies
              continue
            }
            $sortedPolicies = [ordered]@{}
            foreach ($policy in ($policies.Keys | Sort-Object)) {
              $sortedPolicies[$policy] = $policies[$policy]
            }
            $sortedGroups[$group] = $sortedPolicies
          }
          $sortedScripts[$prof] = $sortedGroups
        }
        $script:Config['ScriptsEnabled'] = $sortedScripts
      }

      # Save the configuration only if adding new keys or ordering them changed its content
      Save-Config -ConfigFile $ConfigFile
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      Exit-WithError "No se ha podido cargar el archivo de configuración. $_"
    }
  }
  else {
    Show-Info "No se ha encontrado el archivo de configuración $ConfigFile. Generando uno nuevo..."
    $configIsNew = $true
  }

  if ($configIsNew) {
    # We create and save the new configuration
    try {
      $script:Config = $localConfig
      Save-Config -ConfigFile $ConfigFile
      Show-Success "Archivo de configuración $ConfigFile creado."
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      Exit-WithError "No se ha podido crear el archivo de configuración $ConfigFile. $_"
    }
  }
  else {
    # Compare the global configuration with the local one
    if (-not (Compare-ScriptsEnabled $localConfig)) {
      Show-Warning "El archivo de configuración tiene diferencias en los perfiles, grupos o políticas actuales, comprueba la configuración para ver las diferencias."
    }
    # An exception for a profile or policy that does not exist is never applied: it is probably misspelt
    foreach ($warning in @(Get-PolicyExceptionTargetWarning -PolicyExceptions $script:Config['PolicyExceptions'] -LocalConfig $localConfig)) {
      Show-Warning $warning
    }
    Show-Success "Archivo de configuración $ConfigFile cargado."
  }
}

# Function to create a config object with all default keys, including the current structure of profiles, groups, and policies and optionally print issues found
function Get-LocalConfig {
  param(
    [Parameter()]
    [switch] $PrintAndLog
  )

  # Default value of every key, from the schema (ConfigSchema.ps1). New objects on every call
  $localConfig = Get-ConfigDefault

  $profDirPath = (Resolve-Path -Path (Get-ProfilesRootPath)).Path
  $profDirs = Get-ChildItem -Path $profDirPath -Directory
  if ($PrintAndLog -and -not $profDirs) {
    Show-Warning "No se han encontrado carpetas de perfiles en el directorio '$profDirPath', por lo que no será posible ejecutar ninguna acción."
  }

  foreach ($profDir in ($profDirs | Sort-Object Name)) {
    # If the Scripts key for the profile does not exist, we create it
    if (-not $localConfig.ScriptsEnabled.Contains($profDir.Name)) {
      $localConfig.ScriptsEnabled[$profDir.Name] = [ordered]@{}
    }

    # Policies of the profile: those of its manifest (taken from the catalog or the profile) and its own ones
    try {
      $list = Get-ProfilePolicyList -ProfilePath $profDir.FullName
    }
    catch {
      if (Test-WinEnsExit $_) { throw }
      if ($PrintAndLog) { Show-Warning "No se ha podido leer el manifest del perfil '$($profDir.Name)': $_" }
      continue
    }
    if ($PrintAndLog -and @($list.Groups).Count -eq 0) {
      Show-Warning "No se han encontrado políticas para el perfil '$($profDir.Name)', por lo que no será posible ejecutarlo."
    }

    foreach ($group in @($list.Groups | Sort-Object Name)) {
      # If the group key does not exist in the profile, we create it
      if (-not $localConfig.ScriptsEnabled[$profDir.Name].Contains($group.Name)) {
        $localConfig.ScriptsEnabled[$profDir.Name][$group.Name] = [ordered]@{}
      }
      # We assign true to enable the policy by default. The sort key keeps the order of the keys of version 2.0.0,
      # whatever the extension of the policy files
      foreach ($policyName in @($group.Policies | Sort-Object { "$_.ps1" })) {
        $localConfig.ScriptsEnabled[$profDir.Name][$group.Name][$policyName] = $true
      }
    }
  }
  return $localConfig
}

# Function to compare the ScriptsEnabled between the global and local configurations
function Compare-ScriptsEnabled {
  param(
    [Parameter(Mandatory = $true)]
    $localConfig
  )

  # Convert both to a subset with only the names
  $globalSubset = Get-ScriptsEnabledSubset $script:Config -Reference $localConfig
  $localSubset = Get-ScriptsEnabledSubset $localConfig

  $serializedGlobal = $globalSubset | ConvertTo-Json -Depth 10
  $serializedLocal = $localSubset  | ConvertTo-Json -Depth 10

  return $serializedGlobal -eq $serializedLocal
}

# Function to show the current configuration, allowing to visualize discrepancies between the saved file and the current state
function Show-Config {
  param(
    [Parameter(Mandatory = $true)]
    [string] $ConfigFile
  )

  Show-Header3Lines "CONFIGURACIÓN ACTUAL"

  Show-Header1Line "Configuración general"

  # Descriptions of the keys, from the schema (the same text as the README, without its Markdown marks)
  $configDescriptions = @{}
  foreach ($entry in @(Get-ConfigSchema)) {
    $configDescriptions[$entry.Name] = ConvertTo-ConfigPlainText -Text $entry.Description
  }

  # Print all general config keys except ScriptsEnabled
  foreach ($key in @($script:Config.Keys)) {
    if ($key -ne "ScriptsEnabled") {
      $desc = $configDescriptions[$key]
      $value = Format-ConfigDisplayValue -Name $key -Value $script:Config[$key]
      Write-Host ("{0}: " -f $key) -NoNewline -ForegroundColor Magenta
      Write-Host ("{0} " -f $desc) -ForegroundColor Gray
      Write-Host (" -> Valor actual: ") -NoNewline -ForegroundColor Gray
      Write-Host ("{0}" -f $value) -ForegroundColor Blue
    }
  }

  Show-Header1Line "Configuración relativa a políticas"

  # Get the local configuration
  $localConfig = Get-LocalConfig

  # Create a list of all profiles from the local and global configuration, without duplicates
  $profiles = @(@($localConfig.ScriptsEnabled.Keys) + @($script:Config['ScriptsEnabled'].Keys) | Select-Object -Unique)
  Write-Host "¿Qué configuración quieres visualizar?:" -ForegroundColor White
  Write-Host "0) Todos los perfiles" -ForegroundColor DarkCyan
  $index = 1
  foreach ($prof in $profiles) {
    Write-Host ("{0}) Perfil {1}" -f $index, $prof) -ForegroundColor DarkCyan
    $index++
  }
  Write-Host ("{0}) Ninguno" -f $index) -ForegroundColor DarkCyan
  # The answer is parsed as an integer and compared as a number: comparing the text would accept '10' with three
  # profiles and index past the end of the list
  $choiceNumber = ConvertTo-MenuNumber -Text (Read-Host -Prompt "Introduce el número correspondiente") -Maximum $index

  if ($null -eq $choiceNumber) {
    Write-Host "Selección no válida." -ForegroundColor Red
    return
  }
  elseif ($choiceNumber -eq 0) {
    $profilesToShow = $profiles
  }
  elseif ($choiceNumber -le $profiles.Count) {
    $profilesToShow = @($profiles[$choiceNumber - 1])
  }
  elseif ($choiceNumber -eq $index) {
    Write-Host "Volviendo al menú principal..." -ForegroundColor Gray
    return
  }
  else {
    Write-Host "Selección no válida." -ForegroundColor Red
    return
  }

  $diffLocalNotInGlobal = @{}    # Scripts present in the local config but not in the global
  $diffGlobalNotInLocal = @{}    # Scripts present in the global config but not in the local

  foreach ($prof in $profilesToShow) {
    $diffLocalNotInGlobal[$prof] = @{}
    $diffGlobalNotInLocal[$prof] = @{}

    # Get the groups for the profile in the local and global configurations
    $localGroups = @()
    if ($localConfig.ScriptsEnabled.Contains($prof) -and $localConfig.ScriptsEnabled[$prof]) {
      $localGroups = @($localConfig.ScriptsEnabled[$prof].Keys)
    }
    $globalProfile = $null
    if ($script:Config['ScriptsEnabled'].Contains($prof)) { $globalProfile = $script:Config['ScriptsEnabled'][$prof] }
    $globalGroups = @(Get-ScriptsEnabledEntryKeys $globalProfile)
    # A whole profile set to true or false covers every group and policy: nothing is missing from the configuration
    if ($globalProfile -is [bool]) { $globalGroups = $localGroups }
    $allGroups = @($localGroups + $globalGroups | Select-Object -Unique)

    foreach ($group in $allGroups) {
      $diffLocalNotInGlobal[$prof][$group] = @()
      $diffGlobalNotInLocal[$prof][$group] = @()

      $localScripts = @()
      if (($localConfig.ScriptsEnabled[$prof]) -and ($localConfig.ScriptsEnabled[$prof].Contains($group)) -and $localConfig.ScriptsEnabled[$prof][$group]) {
        $localScripts = @($localConfig.ScriptsEnabled[$prof][$group].Keys)
      }
      $globalScripts = @(Get-ScriptsEnabledEntryKeys $globalProfile -Child $group)
      $globalGroupEntry = $null
      if ($globalProfile -is [System.Collections.IDictionary] -and $globalProfile.Contains($group)) { $globalGroupEntry = $globalProfile[$group] }
      # The same for a whole group set to true or false
      if ($globalProfile -is [bool] -or $globalGroupEntry -is [bool]) { $globalScripts = $localScripts }
      $allScripts = @($localScripts + $globalScripts | Select-Object -Unique)

      foreach ($policyName in $allScripts) {
        if ($globalScripts -notcontains $policyName) {
          # Exists in local but not in global
          $diffLocalNotInGlobal[$prof][$group] += $policyName
        }
        if ($localScripts -notcontains $policyName) {
          # Exists in global but not detected in local
          $diffGlobalNotInLocal[$prof][$group] += $policyName
        }
      }

      # If diffLocalNotInGlobal[$prof][$group] and diffGlobalNotInLocal[$prof][$group] are empty, we remove the group from the dictionaries
      if (-not $diffLocalNotInGlobal[$prof][$group].Count -and -not $diffGlobalNotInLocal[$prof][$group].Count) {
        $diffLocalNotInGlobal[$prof].Remove($group)
        $diffGlobalNotInLocal[$prof].Remove($group)
      }
    }
    # If diffLocalNotInGlobal[$prof] and diffGlobalNotInLocal[$prof] are empty, we remove the group from the dictionaries
    if (-not $diffLocalNotInGlobal[$prof].Count -and -not $diffGlobalNotInLocal[$prof].Count) {
      $diffLocalNotInGlobal.Remove($prof)
      $diffGlobalNotInLocal.Remove($prof)
    }
  }

  # Check if there are discrepancies between the configurations
  $foundDiscrepancies = $false
  foreach ($prof in $profilesToShow) {
    # A profile without differences has been removed from both dictionaries
    if (-not $diffLocalNotInGlobal.Contains($prof)) { continue }
    foreach ($group in @($diffLocalNotInGlobal[$prof].Keys)) {
      if ($diffLocalNotInGlobal[$prof][$group].Count -gt 0) {
        $foundDiscrepancies = $true
        break
      }
    }
    if (-not $foundDiscrepancies) {
      foreach ($group in @($diffGlobalNotInLocal[$prof].Keys)) {
        if ($diffGlobalNotInLocal[$prof][$group].Count -gt 0) {
          $foundDiscrepancies = $true
          break
        }
      }
    }
    if ($foundDiscrepancies) { break }
  }

  # If discrepancies were found, we show a message and the details
  if ($foundDiscrepancies) {
    Show-Header1Line "Discrepancias detectadas en la configuración"
    foreach ($prof in $profilesToShow) {
      if (-not $diffLocalNotInGlobal[$prof] -and -not $diffGlobalNotInLocal[$prof]) {
        continue
      }
      Write-Host "Perfil: $prof" -ForegroundColor Magenta
      # Join the keys of both dictionaries to get all groups with differences
      $groupsWithDiff = @(@($diffLocalNotInGlobal[$prof].Keys) + @($diffGlobalNotInLocal[$prof].Keys) | Select-Object -Unique)
      foreach ($group in $groupsWithDiff) {
        Write-Host " Grupo: $group" -ForegroundColor Cyan
        if ($diffLocalNotInGlobal[$prof].Contains($group) -and $diffLocalNotInGlobal[$prof][$group].Count -gt 0) {
          foreach ($policyName in $diffLocalNotInGlobal[$prof][$group]) {
            Write-Host ""
            Write-Host "  -> La política '$policyName' no se contemplaba en la configuración. No se aplicará salvo que se agregue a la configuración." -ForegroundColor Blue
          }
        }
        if ($diffGlobalNotInLocal[$prof].Contains($group) -and $diffGlobalNotInLocal[$prof][$group].Count -gt 0) {
          foreach ($policyName in $diffGlobalNotInLocal[$prof][$group]) {
            Write-Host ""
            Write-Host "  -> La política '$policyName' se contempla en la configuración pero no se ha encontrado su archivo correspondiente. No se aplicará." -ForegroundColor Yellow
          }
        }
        if ($diffLocalNotInGlobal[$prof].Contains($group) -and $diffLocalNotInGlobal[$prof][$group].Count -gt 0) {
          Write-Host ""
          $userResp = Read-Host "¿Deseas añadir las políticas no contempladas a la configuración global y habilitarlas? (S/N)"
          if ($userResp -match '^[SsYy]') {
            # Merge the local group with the global one. A profile or group set to true or false already covers every
            # policy and has no differences, so it is never merged
            $globalProfileEntry = $script:Config['ScriptsEnabled'][$prof]
            if ($globalProfileEntry -is [bool]) { continue }
            if ($null -eq $globalProfileEntry) {
              $script:Config['ScriptsEnabled'][$prof] = [ordered]@{}
            }
            $globalGroup = $script:Config['ScriptsEnabled'][$prof][$group]
            if ($globalGroup -is [bool]) { continue }
            $localGroup = $localConfig.ScriptsEnabled[$prof][$group]
            $mergedGroup = Merge-PolicyGroup -GlobalGroup $globalGroup -LocalGroup $localGroup
            $script:Config['ScriptsEnabled'][$prof][$group] = $mergedGroup
            Save-Config -ConfigFile $ConfigFile
          }
        }
      }
    }
  }

  # Show the current global configuration
  Show-Header1Line "Estado de las políticas actuales"

  Write-Host "En verde se muestran las políticas habilitadas, en rojo las deshabilitadas, en azul las nuevas que no estaban contempladas en la configuración, y en amarillo las que se encontraban en la configuración pero su archivo no está presente." -ForegroundColor DarkGray
  Write-Host ""

  foreach ($prof in $profilesToShow) {
    Write-Host "Perfil: $prof" -ForegroundColor Magenta
    $profileGroups = $script:Config['ScriptsEnabled'][$prof]
    if ($profileGroups -is [bool]) {
      Show-ScriptsEnabledFlag -Value $profileGroups -Indent ' ' -Scope 'perfil'
      Write-Host ""
      continue
    }
    foreach ($group in @(Get-ScriptsEnabledEntryKeys $profileGroups)) {
      Write-Host " Grupo: $group" -ForegroundColor Cyan

      $globalPolicies = $profileGroups[$group]
      if ($globalPolicies -is [bool]) {
        Show-ScriptsEnabledFlag -Value $globalPolicies -Indent '    ' -Scope 'grupo'
        continue
      }
      $globalScripts = @(Get-ScriptsEnabledEntryKeys $globalPolicies)
      $localScripts = @()
      if (($localConfig.ScriptsEnabled[$prof]) -and ($localConfig.ScriptsEnabled[$prof].Contains($group)) -and $localConfig.ScriptsEnabled[$prof][$group]) {
        $localScripts = @($localConfig.ScriptsEnabled[$prof][$group].Keys)
      }
      $allScripts = @($globalScripts + $localScripts | Select-Object -Unique)
      foreach ($policyName in $allScripts) {
        $color = "Black"
        if ($globalPolicies -is [System.Collections.IDictionary] -and $globalPolicies.Contains($policyName)) {
          $status = $globalPolicies[$policyName]
          if ($status -eq $true) {
            $color = "Green"      # Enabled
          }
          else {
            $color = "Red"        # Disabled
          }
        }
        # If the script is in the global config but not in the local one, it is shown in yellow
        if (($localScripts -notcontains $policyName) -and ($globalScripts -contains $policyName)) {
          $color = "Yellow"
        }
        # If the script is only in the local config, it is shown in blue
        if ($diffLocalNotInGlobal[$prof] -and $diffLocalNotInGlobal[$prof].Contains($group) -and $diffLocalNotInGlobal[$prof][$group] -and $diffLocalNotInGlobal[$prof][$group] -contains $policyName) {
          $color = "Blue"
        }
        Write-Host "    Política: $policyName" -ForegroundColor $color
      }
    }
    Write-Host ""
  }

  Write-Host "Presiona Enter para volver al menú."
  Read-Host
}

# Shows that a whole profile or group of ScriptsEnabled is set to true or false
function Show-ScriptsEnabledFlag {
  param(
    [Parameter(Mandatory = $true)]
    [bool]$Value,
    [Parameter(Mandatory = $true)]
    [string]$Indent,
    [Parameter(Mandatory = $true)]
    [string]$Scope
  )
  if ($Value) { Write-Host "${Indent}Todas las políticas del $Scope están habilitadas (vale true en la configuración)." -ForegroundColor Green }
  else { Write-Host "${Indent}Todas las políticas del $Scope están deshabilitadas (vale false en la configuración)." -ForegroundColor Red }
}

# Keys of a profile or group entry of ScriptsEnabled (with -Child, of one of its entries). A profile or group set to
# true or false instead of an object has no keys
function Get-ScriptsEnabledEntryKeys {
  param(
    [Parameter()]
    [AllowNull()]
    $Entry,
    [Parameter()]
    [string]$Child = ''
  )
  if ($Child) {
    if ($Entry -isnot [System.Collections.IDictionary] -or -not $Entry.Contains($Child)) { return @() }
    $Entry = $Entry[$Child]
  }
  if ($Entry -is [System.Collections.IDictionary]) { return @($Entry.Keys) }
  return @()
}

# Function to extract a subset of the configuration with only ScriptsEnabled and the names of its profiles, groups, and policies
function Get-ScriptsEnabledSubset {
  param(
    [Parameter(Mandatory = $true)]
    $Config,
    # A profile or group of Config set to true or false covers every group and policy that Reference has for it
    [Parameter()]
    [AllowNull()]
    $Reference = $null
  )
  $referenceEnabled = $null
  if ($null -ne $Reference) { $referenceEnabled = Get-PropertyValue $Reference 'ScriptsEnabled' }

  $scriptsEnabled = Get-PropertyValue $Config 'ScriptsEnabled'
  if (-not $scriptsEnabled) {
    return @{ Scripts = @{} }
  }

  $subset = @{}

  foreach ($profileName in @($scriptsEnabled.Keys)) {
    $subset[$profileName] = @{}

    $groupDict = $scriptsEnabled[$profileName]
    $referenceGroups = $null
    if ($referenceEnabled -is [System.Collections.IDictionary] -and $referenceEnabled.Contains($profileName)) { $referenceGroups = $referenceEnabled[$profileName] }
    if ($groupDict -is [bool]) { $groupDict = $referenceGroups }
    foreach ($grupoName in @(Get-ScriptsEnabledEntryKeys $groupDict)) {
      $subset[$profileName][$grupoName] = @()

      $polDict = $groupDict[$grupoName]
      if ($polDict -is [bool] -and $referenceGroups -is [System.Collections.IDictionary] -and $referenceGroups.Contains($grupoName)) { $polDict = $referenceGroups[$grupoName] }
      foreach ($policyName in @(Get-ScriptsEnabledEntryKeys $polDict)) {
        # Only include the policy name, not its value
        $subset[$profileName][$grupoName] += $policyName
      }
    }
  }

  return $subset
}

# Function to merge a policy group from the local configuration into the global one, keeping the global group's values and adding local group's new policies
function Merge-PolicyGroup {
  param(
    [Parameter()]
    [hashtable]$GlobalGroup,
    [Parameter()]
    [hashtable]$LocalGroup
  )

  if ($null -eq $GlobalGroup) {
    $GlobalGroup = [ordered]@{}
  }
  if ($null -eq $LocalGroup) {
    $LocalGroup = [ordered]@{}
  }

  # Get all keys from both groups, ensuring uniqueness
  $allKeys = @(@($GlobalGroup.Keys) + @($LocalGroup.Keys) | Select-Object -Unique)

  # Sort the keys; if they have numeric prefixes, sort them naturally
  $sortedKeys = $allKeys | Sort-Object {
    if ($_ -match '^(\d+)_') {
      [int]$matches[1]
    }
    else {
      $_
    }
  }

  $mergedGroup = [ordered]@{}
  foreach ($key in $sortedKeys) {
    # If the key exists in the global group, keep its value (true/false)
    if ($GlobalGroup.ContainsKey($key)) {
      $mergedGroup[$key] = $GlobalGroup[$key]
    }
    # If it doesn't exist in global but does in local, add it
    elseif ($LocalGroup.ContainsKey($key)) {
      $mergedGroup[$key] = $LocalGroup[$key]
    }
  }

  return $mergedGroup
}

# Function to save the current configuration to a file. The file is only written when its content changes, so that
# checking a profile does not modify it. Unknown keys of the file are kept (they are reported when it is loaded)
function Save-Config {
  param(
    [Parameter(Mandatory = $true)]
    [string] $ConfigFile
  )

  $configFilePath = Get-ConfigFilePath -ConfigFile $ConfigFile

  try {
    $content = [ordered]@{}
    foreach ($key in @($script:Config.Keys)) { $content[$key] = $script:Config[$key] }

    $onDisk = $null
    if (Test-Path -LiteralPath $configFilePath -PathType Leaf) {
      try {
        $onDisk = ConvertTo-HashtableRecursive -Object (Get-Content -LiteralPath $configFilePath -Raw -Encoding UTF8 | ConvertFrom-Json) -Ordered
      }
      catch {
        $onDisk = $null
      }
      if ($onDisk -is [System.Collections.IDictionary]) {
        foreach ($key in @($onDisk.Keys)) {
          if (-not $content.Contains($key)) { $content[$key] = $onDisk[$key] }
        }
      }
    }

    # Each version of PowerShell formats the JSON differently, so the content is compared
    $changed = $null -eq $onDisk -or (($onDisk | ConvertTo-Json -Depth 10 -Compress) -ne ($content | ConvertTo-Json -Depth 10 -Compress))
    if ($changed) {
      # The previous file is kept as config.json.bak (byte by byte), so that a change made by the tool can be undone.
      # If the copy fails, the file is not overwritten
      if (Test-Path -LiteralPath $configFilePath -PathType Leaf) {
        [System.IO.File]::Copy($configFilePath, "$configFilePath.bak", $true)
        Show-Info -Message "Copia del archivo de configuración anterior guardada en $ConfigFile.bak." -NoConsole
      }
      # UTF-8 with BOM in both versions of PowerShell, so that Windows PowerShell 5.1 reads the accents of the legal notice
      $jsonString = $content | ConvertTo-Json -Depth 10
      [System.IO.File]::WriteAllText($configFilePath, $jsonString, [System.Text.UTF8Encoding]::new($true))
      Show-Info -Message "Archivo de configuración $ConfigFile guardado." -NoConsole
    }
  }
  catch {
    if (Test-WinEnsExit $_) { throw }
    Exit-WithError "No se ha podido guardar el archivo de configuración. $_"
  }
}

# Number chosen in a menu: the integer of the text if it is between -Minimum and -Maximum, otherwise $null (empty,
# not a number, '2a', out of range...)
function ConvertTo-MenuNumber {
  param(
    [Parameter()]
    [AllowNull()]
    [AllowEmptyString()]
    [string]$Text,
    [Parameter()]
    [int]$Minimum = 0,
    [Parameter(Mandatory = $true)]
    [int]$Maximum
  )
  if ([string]::IsNullOrWhiteSpace($Text)) { return $null }
  $number = 0
  if (-not [int]::TryParse($Text.Trim(), [System.Globalization.NumberStyles]::None, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$number)) {
    return $null
  }
  if ($number -lt $Minimum -or $number -gt $Maximum) { return $null }
  return $number
}

# Text of the value of a configuration key for Show-Config
function Format-ConfigDisplayValue {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Name,
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )
  if ($null -eq $Value) { return '(sin valor)' }
  if ($Value -is [bool]) { return $(if ($Value) { 'Habilitado' } else { 'Deshabilitado' }) }
  if ($Value -is [string]) { return $(if ($Value -eq '') { '(vacío)' } else { $Value }) }
  if ($Value -is [System.Array]) {
    if (@($Value).Count -eq 0) { return '(ninguna)' }
    return (@($Value | ForEach-Object { "$_" }) -join ', ')
  }
  if ($Name -eq 'PolicyExceptions' -and $Value -is [System.Collections.IDictionary]) {
    # One line per profile with the policies that have an exception
    $parts = foreach ($profileName in @($Value.Keys)) {
      $policies = $Value[$profileName]
      $names = @(if ($policies -is [System.Collections.IDictionary]) { $policies.Keys })
      if ($names.Count -gt 0) { "$profileName ($($names.Count)): $($names -join ', ')" }
    }
    $parts = @($parts)
    if ($parts.Count -eq 0) { return '(ninguna)' }
    return ($parts -join '; ')
  }
  if ($Value -is [System.Collections.IDictionary]) { return ($Value | ConvertTo-Json -Depth 10 -Compress) }
  return "$Value"
}

# Copy of PolicyExceptions in which the integers of Value read as Int64 (PowerShell 7 reads every JSON integer as
# Int64) become Int32 when they fit, so that an exception has the same value in both versions of PowerShell
function ConvertTo-PolicyExceptionsNormalized {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$PolicyExceptions
  )
  if ($PolicyExceptions -isnot [System.Collections.IDictionary]) { return $PolicyExceptions }
  foreach ($profileName in @($PolicyExceptions.Keys)) {
    $policies = $PolicyExceptions[$profileName]
    if ($policies -isnot [System.Collections.IDictionary]) { continue }
    foreach ($policyName in @($policies.Keys)) {
      $exception = $policies[$policyName]
      if ($exception -isnot [System.Collections.IDictionary] -or -not $exception.Contains('Value')) { continue }
      $value = $exception['Value']
      if ($value -is [System.Array]) {
        $exception['Value'] = [object[]]@($value | ForEach-Object { ConvertTo-ConfigInt32 $_ })
      }
      else {
        $exception['Value'] = ConvertTo-ConfigInt32 $value
      }
    }
  }
  return $PolicyExceptions
}

# An Int64 that fits in an Int32 as Int32; any other value as it is
function ConvertTo-ConfigInt32 {
  param([Parameter()][AllowNull()][object]$Value)
  if ($Value -is [long] -and $Value -ge [int]::MinValue -and $Value -le [int]::MaxValue) { return [int]$Value }
  return $Value
}

# Warnings for the exceptions of PolicyExceptions whose profile or policy does not exist in the profiles of the tool
# (-LocalConfig is the result of Get-LocalConfig). Such an exception is never applied, so it is probably misspelt
function Get-PolicyExceptionTargetWarning {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$PolicyExceptions,
    [Parameter(Mandatory = $true)]
    [System.Collections.IDictionary]$LocalConfig
  )
  $warnings = New-Object System.Collections.Generic.List[string]
  if ($PolicyExceptions -isnot [System.Collections.IDictionary]) { return $warnings.ToArray() }
  $profiles = $LocalConfig['ScriptsEnabled']
  foreach ($profileName in @($PolicyExceptions.Keys)) {
    if ($profiles -isnot [System.Collections.IDictionary] -or -not $profiles.Contains($profileName)) {
      $warnings.Add("PolicyExceptions: el perfil '$profileName' no existe, por lo que sus excepciones no se tendrán en cuenta. Revisa si está mal escrito.")
      continue
    }
    $knownPolicies = @(foreach ($groupName in @($profiles[$profileName].Keys)) { @($profiles[$profileName][$groupName].Keys) })
    $policies = $PolicyExceptions[$profileName]
    foreach ($policyName in @(if ($policies -is [System.Collections.IDictionary]) { $policies.Keys })) {
      if ($knownPolicies -notcontains $policyName) {
        $warnings.Add("PolicyExceptions: la política '$policyName' no existe en el perfil '$profileName', por lo que su excepción no se tendrá en cuenta. Revisa si está mal escrita.")
      }
    }
  }
  return $warnings.ToArray()
}