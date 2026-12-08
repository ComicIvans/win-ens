###############################################################################
# ProfileExecutor.ps1
# Functions to execute profiles, its groups and policies
###############################################################################

Import-Module "$PSScriptRoot\PolicyExecutor.ps1"
Import-Module "$PSScriptRoot\Manifest.ps1"
Import-Module "$PSScriptRoot\BackupStore.ps1"
Import-Module "$PSScriptRoot\SafeOperation.ps1"

$Global:GroupMetaStore = [ordered]@{}
$Global:PolicyMetaStore = [ordered]@{}

# Returns the number of policies planned to change (Set) or to be restored (Restore) in the given groups
function Get-PlannedPolicyCount {
  param(
    [Parameter()]
    [object[]]$Groups = @()
  )
  $count = 0
  foreach ($g in $Groups) {
    $planned = $Global:GroupMetaStore[$g.Name].Planned
    if ($planned) { $count += $planned.Count }
  }
  return $count
}

# Asks the user to confirm. Non-interactive executions do not ask
function Confirm-ProfileStep {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Message
  )
  if (-not $Global:Info.Interactive) { return $true }
  if (Get-Command -Name Confirm-Execution -ErrorAction SilentlyContinue) {
    return (Confirm-Execution -Message $Message)
  }
  return $true
}

# Excludes from the plan the policies that could cut off the remote access of this session or the integration of this
# virtual machine with its hypervisor. Policies are tagged with AccessRisk = 'RemoteDesktop' or 'VirtualMachine'.
# Interactive executions ask; non-interactive ones exclude them unless -Force is used. Returns 'Continue' or 'Cancel'
function Resolve-AccessRiskPolicies {
  param(
    [Parameter()]
    [object[]]$Groups = @()
  )

  $risky = @(foreach ($g in $Groups) {
      $planned = $Global:GroupMetaStore[$g.Name].Planned
      foreach ($name in @($planned.Keys)) {
        $policyMeta = $Global:PolicyMetaStore[$g.Name][$name]
        if ($policyMeta.AccessRisk) {
          [PSCustomObject]@{ Group = $g.Name; Name = $name; Risk = "$($policyMeta.AccessRisk)"; Description = $policyMeta.Description }
        }
      }
    })
  if ($risky.Count -eq 0) { return 'Continue' }

  $remoteSession = ($risky.Risk -contains 'RemoteDesktop') -and (Test-RemoteDesktopSession)
  $platform = if ($risky.Risk -contains 'VirtualMachine') { Get-VirtualizationPlatform } else { $null }
  $affected = @($risky | Where-Object { ($_.Risk -eq 'RemoteDesktop' -and $remoteSession) -or ($_.Risk -eq 'VirtualMachine' -and $platform) })
  if ($affected.Count -eq 0) { return 'Continue' }

  Write-Host ""
  if ($remoteSession) {
    Show-Warning "Se está ejecutando en una sesión de Escritorio remoto y el perfil incluye políticas que pueden impedir el acceso por Escritorio remoto (servicios, permisos, cortafuegos o cuentas con contraseña en blanco). La sesión actual normalmente se mantiene, pero no podrás volver a conectarte tras desconectarte o reiniciar."
  }
  if ($platform) {
    Show-Warning "Este equipo es una máquina virtual ($platform) y el perfil deshabilita los servicios de integración con el hipervisor (apagado ordenado, sincronización horaria, intercambio de datos, copias de seguridad del host...)."
  }
  Show-Warning "Políticas afectadas:"
  foreach ($p in $affected) {
    Show-Warning "  - [$($p.Group)] [$($p.Name)] $($p.Description)"
  }

  $decision = 'Exclude'
  if ($Global:Info.Force) {
    $decision = 'Apply'
  }
  elseif ($Global:Info.Interactive -and -not $Global:Info.WhatIf) {
    Write-Host ""
    Write-Host "1) Excluir estas políticas de esta ejecución (recomendado)" -ForegroundColor DarkCyan
    Write-Host "2) Aplicarlas igualmente" -ForegroundColor DarkCyan
    Write-Host "3) Cancelar" -ForegroundColor DarkCyan
    while ($true) {
      $answer = "$(Read-Host -Prompt 'Elige una opción (1-3)')".Trim()
      if ($answer -eq '1') { $decision = 'Exclude'; break }
      if ($answer -eq '2') { $decision = 'Apply'; break }
      if ($answer -eq '3') { return 'Cancel' }
      Write-Host "Selección no válida." -ForegroundColor Yellow
    }
  }

  if ($decision -eq 'Apply') {
    Show-Warning "Se aplicarán también las políticas que pueden cortar el acceso remoto o la integración con el hipervisor."
    return 'Continue'
  }

  foreach ($p in $affected) {
    [void]$Global:GroupMetaStore[$p.Group].Planned.Remove($p.Name)
    # The excluded policy is not run: its status and, if nothing else is planned, the status of its group are final
    $groupInfo = $Global:GroupMetaStore[$p.Group].GroupInfo
    $excludedInfo = @($groupInfo.Policies | Where-Object { $_.Name -eq $p.Name })[0]
    if ($excludedInfo) { $excludedInfo.Status = 'Skipped' }
    if ($Global:GroupMetaStore[$p.Group].Planned.Count -eq 0) { $groupInfo.Status = 'Completed' }
    $reason = if ($p.Risk -eq 'RemoteDesktop') {
      "No se ha aplicado para no perder el acceso por Escritorio remoto. Aplícala desde la consola local o ejecuta de nuevo con -Force."
    }
    else {
      "No se ha aplicado para no romper la integración de la máquina virtual con el hipervisor. Aplícala si el entorno lo permite ejecutando de nuevo con -Force."
    }
    Add-ManualAction -GroupName $p.Group -PolicyName $p.Name -Reason $reason
  }
  Show-Warning "Se han excluido $($affected.Count) política(s) de esta ejecución. Al final se mostrarán como pendientes."
  return 'Continue'
}

# Shows the policies that are going to change, reusing each policy's Test action
function Show-PlannedChanges {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter(Mandatory = $true)]
    [string]$ProfilePath,
    [Parameter()]
    [object[]]$Groups = @()
  )

  Show-Header3Lines "CAMBIOS PREVISTOS"
  $count = Get-PlannedPolicyCount -Groups $Groups
  if ($count -eq 0) {
    if (@($Global:Info.ManualActions | Where-Object { $_ }).Count -gt 0) {
      Show-Info "[$ProfileName] No hay cambios que la herramienta pueda aplicar. Al final se mostrarán las acciones manuales pendientes."
    }
    else {
      Show-Success "[$ProfileName] El equipo ya cumple con el perfil: no hay cambios que aplicar."
    }
    return
  }
  foreach ($g in $Groups) {
    Invoke-Group -ProfileName $ProfileName -ProfilePath $ProfilePath -GroupName $g.Name -GroupMeta $Global:GroupMetaStore[$g.Name] -Manifest $g -Action "Test"
  }
  Write-Host ""
  Show-Info "[$ProfileName] Se ajustarán $count política(s): se aplicará el valor de la columna 'Expected' en lugar del de 'Current'."
}

# Creates a backup folder with its metadata and runs the Backup action of every group. Returns the metadata object
function Invoke-BackupPhase {
  param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter(Mandatory = $true)]
    [string]$ProfilePath,
    [Parameter()]
    [object[]]$Groups = @(),
    [Parameter(Mandatory = $true)]
    [string]$FolderPath,
    [Parameter(Mandatory = $true)]
    [System.Collections.IDictionary]$Metadata
  )

  New-Item -Path $FolderPath -ItemType Directory -Force | Out-Null
  Save-BackupMetadata -FolderPath $FolderPath -Metadata $Metadata

  foreach ($g in $Groups) {
    $groupName = $g.Name
    try {
      Show-Info -Message "[$GroupName] Realizando copia de respaldo..."
      Invoke-Group -ProfileName $ProfileName -ProfilePath $ProfilePath -GroupName $groupName -GroupMeta $Global:GroupMetaStore[$groupName] -Manifest $g -Action "Backup"
    }
    catch {
      $Global:GroupMetaStore[$groupName].GroupInfo.Status = 'Aborted'
      Save-GlobalInfo
      Exit-WithError "[$ProfileName] Ha ocurrido un problema realizando la copia de respaldo del grupo '$groupName': $_"
      continue
    }
    Show-Success -Message "[$GroupName] Copia de respaldo realizada." -NoConsole
  }

  Complete-BackupMetadata -FolderPath $FolderPath -Metadata $Metadata -GroupOrder @($Groups | ForEach-Object { $_.Name })
}

# Function to execute a profile
function Invoke-Profile {
  param (
    [Parameter(Mandatory = $true)]
    [string]$ProfileName
  )

  # Reset the state of any previous run in this session (the interactive menu can run several actions)
  $Global:SecpolLines = $null
  $Global:GroupMetaStore = [ordered]@{}
  $Global:PolicyMetaStore = [ordered]@{}
  $Global:Info.Profile = $null
  $Global:Info.Error = ''
  $Global:Info.ManualActions = @()
  $Global:Info.PlannedChanges = 0
  $Global:Info | Add-Member -NotePropertyName AppliedChanges -NotePropertyValue 0 -Force

  # A version of Windows that no longer receives security updates (checked before the profile) is a pending manual
  # action. A version that only receives them with ESU is just a warning, because enrollment cannot be checked
  if ($Global:Info.Action -ne 'Restore' -and $Global:Info.PSObject.Properties['System'] -and $Global:Info.System -and
    $Global:Info.System.Support -and $Global:Info.System.Support.Status -eq 'Unsupported') {
    Add-ManualAction -GroupName 'Sistema' -PolicyName 'Windows_Support' -Reason $Global:Info.System.Support.Message
  }

  # User hives left mounted by an interrupted execution
  try {
    Clear-StaleUserHiveMount
  }
  catch {
    Show-Warning "No se han podido revisar los registros de usuario montados: $_" -NoConsole
  }

  $isSet =$Global:Info.Action -eq "Set"
  $isRestore = $Global:Info.Action -eq "Restore"
  $isWhatIf = $isSet -and [bool]$Global:Info.WhatIf

  # Load the profile's info object
  $profilePath = Join-Path $PSScriptRoot "..\Profiles\$ProfileName"
  if (-not (Test-SafeName $ProfileName) -or -not (Test-Path -LiteralPath $profilePath -PathType Container)) {
    Exit-WithError "[$ProfileName] No se encontró la carpeta del perfil."
    return
  }

  # Object with profile's execution information
  $ProfileInfo = [PSCustomObject]@{
    Name   = $ProfileName
    Status = 'Pending'
    Groups = @()  # Will contain references to Info objects of each group
  }

  # Check if profile is enabled. A restore does not depend on the current configuration
  if (-not $isRestore -and -not $Global:Config.ScriptsEnabled[$ProfileName]) {
    $ProfileInfo.Status = 'Skipped'
    Show-Info -Message "[$ProfileName] Perfil no presente en la configuración. Saltando ejecución."
    Save-GlobalInfo
    return
  }

  $Global:Info.Profile = $ProfileInfo
  $ProfileInfo.Status = 'Running'
  Save-GlobalInfo

  # Header
  $headerSuffix = if ($isWhatIf) { " (SIMULACIÓN)" } else { "" }
  Show-Header3Lines "PERFIL $($ProfileName.Replace('_', ' ').ToUpper())$headerSuffix"
  Show-Info -Message "[$ProfileName] Ejecutando la acción '$($Global:Info.Action)'." -NoConsole

  # Groups and policies to execute: the profile manifest, or the content of the backup for a restore
  $profileManifest = Get-ProfileManifest -ProfileName $ProfileName
  # Guide the profile follows, shown and recorded in the reports
  if ($profileManifest -and $profileManifest.Baseline) {
    $baseline = $profileManifest.Baseline
    $ProfileInfo | Add-Member -NotePropertyName Baseline -NotePropertyValue $baseline -Force
    Show-Info "[$ProfileName] Guía de referencia: $($baseline.Guide) (categoría $($baseline.Category), información $($baseline.Information))."
  }
  if ($isRestore) {
    try {
      $groups = @(Get-RestorePlan -FolderPath $Global:BackupFolderPath -Manifest $profileManifest)
    }
    catch {
      Exit-WithError "[$ProfileName] No se ha podido leer la copia de seguridad: $_" -Code -2
      return
    }
  }
  else {
    # The manifest is the list of policies the profile requires: if any of them is missing (an incomplete copy of the
    # tool), the result and the evidence report would leave it out, and a Test could end as compliant
    $missingPolicies = @(if ($profileManifest -and $profileManifest.PSObject.Properties['Missing']) { @($profileManifest.Missing) | Where-Object { $_ } })
    if ($missingPolicies.Count -gt 0) {
      $ProfileInfo.Status = 'Cancelled'
      Save-GlobalInfo
      Exit-WithError "[$ProfileName] Faltan $($missingPolicies.Count) políticas del perfil, que no existen ni en el perfil ni en el catálogo de políticas ($($missingPolicies -join ', ')). La copia de la herramienta está incompleta: vuelve a descargarla."
      return
    }
    $groups = @(if ($profileManifest -and $profileManifest.Groups) { $profileManifest.Groups })
  }

  if ($groups.Count -eq 0) {
    if ($isRestore) {
      Show-Warning "[$ProfileName] La copia de seguridad no contiene ninguna política. No se ejecutará ninguna acción."
    }
    else {
      Show-Warning "[$ProfileName] No se encontraron grupos en el manifest del perfil. No se ejecutará ninguna acción."
    }
  }
  else {
    # First iteration: Initialize all groups and policies
    foreach ($g in $groups) {
      $groupName = $g.Name
      try {
        Show-Info -Message "[$GroupName] Inicializando grupo..."
        $Global:GroupMetaStore[$groupName] = [PSCustomObject]@{
          Name               = $groupName
          ShouldExecute      = $true
          Initialized        = $false
          BackupFilePath     = $null
          Backup             = $null
          Planned            = $null   # Policies to change (Set) or restore (Restore) in this execution
          PreRestoreFilePath = $null
          PreRestoreBackup   = $null
          GroupInfo          = [PSCustomObject]@{
            Name     = $GroupName
            Status   = 'Pending'
            Policies = @()  # Here we will store references to the Info objects of each policy
          }
        }
        $ProfileInfo.Groups += $Global:GroupMetaStore[$groupName].GroupInfo
        Invoke-Group -ProfileName $ProfileName -ProfilePath $profilePath -GroupName $groupName -GroupMeta $Global:GroupMetaStore[$groupName] -Manifest $g -Action "Initialize"
      }
      catch {
        $Global:GroupMetaStore[$groupName].GroupInfo.Status = 'Aborted'
        Save-GlobalInfo
        Exit-WithError "[$ProfileName] Ha ocurrido un problema inicializando el grupo '$groupName': $_"
        continue
      }
      Show-Success -Message "[$GroupName] Grupo inicializado." -NoConsole
    }

    # Filter groups that should be executed and have been initialized
    $ExecutableGroups = @($groups | Where-Object {
        $groupName = $_.Name
        $Global:GroupMetaStore[$groupName].ShouldExecute -and $Global:GroupMetaStore[$groupName].Initialized
      })

    if ($isSet) {
      # Plan: only the policies that do not comply are changed (and backed up)
      foreach ($g in $ExecutableGroups) {
        $planned = [ordered]@{}
        foreach ($name in $Global:PolicyMetaStore[$g.Name].Keys) {
          $policyMeta = $Global:PolicyMetaStore[$g.Name][$name]
          if (-not $policyMeta.Initialized -or $policyMeta.IsValid) { continue }
          if ($policyMeta.ManualActionOnly) {
            # The tool cannot change anything for this policy: it is reported as a manual action and it is not
            # counted as a change (no backup, restore point or restart notice for it)
            Add-ManualAction -GroupName $g.Name -PolicyName $name -Reason "$($policyMeta.ManualActionReason)"
            continue
          }
          $planned[$name] = $true
          # Information the operator needs before the policy is applied (for example, a generic value that should be customised)
          if ($policyMeta.SetNotice) {
            Show-Warning "[$($g.Name)] [$name] $($policyMeta.SetNotice)"
          }
        }
        $Global:GroupMetaStore[$g.Name].Planned = $planned
      }

      if ((Resolve-AccessRiskPolicies -Groups $ExecutableGroups) -eq 'Cancel') {
        $ProfileInfo.Status = 'Cancelled'
        Save-GlobalInfo
        return
      }

      $ExecutableGroups = @($ExecutableGroups | Where-Object { $Global:GroupMetaStore[$_.Name].Planned.Count -gt 0 })
      $Global:Info.PlannedChanges = Get-PlannedPolicyCount -Groups $ExecutableGroups
      Save-GlobalInfo

      Show-PlannedChanges -ProfileName $ProfileName -ProfilePath $profilePath -Groups $ExecutableGroups

      if ($isWhatIf -or $Global:Info.PlannedChanges -eq 0) {
        if ($isWhatIf) {
          Show-Info "[$ProfileName] Simulación: no se ha modificado nada en el equipo."
        }
        $ProfileInfo.Status = 'Completed'
        Save-GlobalInfo
        return
      }

      if (-not (Confirm-ProfileStep "Se van a aplicar $($Global:Info.PlannedChanges) cambio(s) del perfil '$ProfileName' en este equipo. Antes se creará una copia de seguridad de los valores actuales$(if ($Global:Config.CreateRestorePoint) { ' y un punto de restauración del sistema' }).")) {
        $ProfileInfo.Status = 'Cancelled'
        Save-GlobalInfo
        return
      }

      # System restore point, as a last resort if the tool itself cannot restore the computer
      if ($Global:Config.CreateRestorePoint) {
        Show-Info "[$ProfileName] Creando un punto de restauración del sistema..."
        $restorePoint = New-SystemRestorePoint -Description "WIN-ENS: antes de aplicar el perfil $ProfileName"
        if ($restorePoint.Created) {
          Show-Success "[$ProfileName] $($restorePoint.Message)"
        }
        else {
          Show-Warning "[$ProfileName] No hay un punto de restauración nuevo. $($restorePoint.Message) La copia de seguridad de la herramienta se creará igualmente."
          if (-not (Confirm-ProfileStep "¿Continuar sin un punto de restauración nuevo?")) {
            $ProfileInfo.Status = 'Cancelled'
            Save-GlobalInfo
            return
          }
        }
      }

      # Second iteration: Backup of the policies that are going to change
      if (-not $Global:BackupFolderPath) {
        Exit-WithError "[$ProfileName] No se ha definido la carpeta de la copia de seguridad." -Code -2
        return
      }
      try {
        Invoke-BackupPhase -ProfileName $ProfileName -ProfilePath $profilePath -Groups $ExecutableGroups -FolderPath $Global:BackupFolderPath `
          -Metadata (New-BackupMetadata -Kind Set -ProfileName $ProfileName)
      }
      catch {
        Exit-WithError "[$ProfileName] No se ha podido crear la copia de seguridad: $_" -Code -2
        return
      }
      Remove-EmptyBackupFolder -FolderPath $Global:BackupFolderPath
    }
    elseif ($isRestore) {
      # Plan: only the policies whose current value differs from the backup are copied and restored. A policy whose
      # check could not run is planned, so that the restore reports the problem
      foreach ($g in $ExecutableGroups) {
        try {
          Invoke-Group -ProfileName $ProfileName -ProfilePath $profilePath -GroupName $g.Name -GroupMeta $Global:GroupMetaStore[$g.Name] -Manifest $g -Action "RestorePending"
        }
        catch {
          Exit-WithError "[$ProfileName] Ha ocurrido un problema comprobando qué hay que restaurar en el grupo '$($g.Name)': $_"
        }
        $planned = [ordered]@{}
        $groupInfo = $Global:GroupMetaStore[$g.Name].GroupInfo
        foreach ($name in $Global:PolicyMetaStore[$g.Name].Keys) {
          $policyMeta = $Global:PolicyMetaStore[$g.Name][$name]
          $policyInfo = @($groupInfo.Policies | Where-Object { $_.Name -eq $name })[0]
          if ($policyMeta.RestorePending -ne $false) {
            $planned[$name] = $true
            if ($policyInfo) { $policyInfo.Status = 'Pending' }
          }
          elseif ($policyInfo) {
            # Not restored: it already has the value of the backup, or the backup holds no value that can be restored
            $policyInfo.Status = if ($policyMeta.RestoreUnavailable) { 'Skipped' } else { 'Compliant' }
          }
        }
        $Global:GroupMetaStore[$g.Name].Planned = $planned
        if ($planned.Count -eq 0) { $groupInfo.Status = 'Completed' }
      }
      Save-GlobalInfo
      if ((Get-PlannedPolicyCount -Groups $ExecutableGroups) -eq 0) {
        $unrestorable = @($Global:Info.ManualActions | Where-Object { $_ }).Count
        if ($unrestorable -gt 0) {
          Show-Warning "[$ProfileName] No hay nada que se pueda restaurar automáticamente: $unrestorable política(s) no tienen el valor de la copia y requieren una acción manual."
        }
        else {
          Show-Success "[$ProfileName] El equipo ya tiene los valores de la copia: no hay nada que restaurar."
        }
      }

      # A copy taken before a restore holds hardened values: restoring it applies the profile again, so the same
      # remote access and virtual machine checks of a Set are needed. They are skipped only when the metadata proves
      # that the copy was taken when applying the profile; copies without valid metadata are checked too
      $sourceKind = $null
      try {
        $sourceMetadata = Read-BackupMetadata -FolderPath $Global:BackupFolderPath
        if ($sourceMetadata -and $sourceMetadata.Kind) { $sourceKind = "$($sourceMetadata.Kind)" }
      }
      catch {
        Show-Warning "[$ProfileName] No se han podido leer los metadatos de la copia: $_"
      }
      if ($sourceKind -ne 'Set' -and (Resolve-AccessRiskPolicies -Groups $ExecutableGroups) -eq 'Cancel') {
        $ProfileInfo.Status = 'Cancelled'
        Save-GlobalInfo
        return
      }

      $ExecutableGroups = @($ExecutableGroups | Where-Object { $Global:GroupMetaStore[$_.Name].Planned.Count -gt 0 })
      $Global:Info.PlannedChanges = Get-PlannedPolicyCount -Groups $ExecutableGroups
      Save-GlobalInfo

      # Copy of the current state before restoring, so that the restore itself can be undone. Nothing is restored without it
      if ($ExecutableGroups.Count -gt 0) {
        if (-not $Global:PreRestoreFolderPath) {
          Exit-WithError "[$ProfileName] No se ha definido la carpeta para la copia del estado actual." -Code -2
          return
        }
        $errorsBefore = Get-ExecutionErrorCount
        try {
          Invoke-BackupPhase -ProfileName $ProfileName -ProfilePath $profilePath -Groups $ExecutableGroups -FolderPath $Global:PreRestoreFolderPath `
            -Metadata (New-BackupMetadata -Kind PreRestore -ProfileName $ProfileName -SourceBackup (Split-Path -Path $Global:BackupFolderPath -Leaf))
        }
        catch {
          Exit-WithError "[$ProfileName] No se ha podido guardar una copia del estado actual, por lo que no se restaurará nada: $_" -Code -2
          return
        }
        if ((Get-ExecutionErrorCount) -gt $errorsBefore) {
          Exit-WithError "[$ProfileName] La copia del estado actual no se ha completado, por lo que no se restaurará nada." -Code -2
          return
        }
        Remove-EmptyBackupFolder -FolderPath $Global:PreRestoreFolderPath
        Show-Info "[$ProfileName] Copia del estado actual guardada en '$(Split-Path -Path $Global:PreRestoreFolderPath -Leaf)'."
      }
    }

    # The restart notice is saved before changing anything, so that it survives an interrupted execution. The previous
    # notice is kept, to put it back if a restore ends up changing nothing (every value already was the original one)
    $markerWritten = $false
    $previousMarker = $null
    if (($isSet -or $isRestore) -and $Global:Info.PlannedChanges -gt 0 -and $Global:PendingRestartPath) {
      try {
        if (Test-Path -LiteralPath $Global:PendingRestartPath -PathType Leaf) {
          $previousMarker = [System.IO.File]::ReadAllText($Global:PendingRestartPath)
        }
        $markerWritten = $true
        Set-PendingRestartMarker -Path $Global:PendingRestartPath -ProfileName $ProfileName -Action $Global:Info.Action
      }
      catch {
        Show-Warning "[$ProfileName] No se ha podido guardar el aviso de reinicio pendiente: $_" -NoConsole
      }
    }

    # Third iteration: Execute the action for each group
    foreach ($g in $ExecutableGroups) {
      $groupName = $g.Name
      try {
        Show-Info -Message "[$GroupName] Ejecutando la acción '$($Global:Info.Action)'." -NoConsole
        Invoke-Group -ProfileName $ProfileName -ProfilePath $profilePath -GroupName $groupName -GroupMeta $Global:GroupMetaStore[$groupName] -Manifest $g -Action $Global:Info.Action
      }
      catch {
        $Global:GroupMetaStore[$groupName].GroupInfo.Status = 'Aborted'
        Save-GlobalInfo
        Exit-WithError "[$ProfileName] Ha ocurrido un problema ejecutando el grupo '$groupName': $_"
        continue
      }
      Show-Success -Message "[$GroupName] Grupo ejecutado." -NoConsole
      $Global:GroupMetaStore[$groupName].GroupInfo.Status = 'Completed'
      Save-GlobalInfo
    }

    # Fourth to n iterations: Validate "Set" or "Restore" results
    if (($isSet -or $isRestore) -and $ExecutableGroups.Count -gt 0 -and $Global:Config.MaxValidationIterations -gt 0) {
      Show-Header1Line "Validación de la acción"
      $loopCount = 0
      do {
        $loopCount++
        $Global:AnyPolicyNotValidated = $false
        $Global:SecpolLines = $null
        foreach ($g in $ExecutableGroups) {
          $groupName = $g.Name
          try {
            Show-Info -Message "[$GroupName] Validando el grupo (iteración nº $loopCount)..."
            Invoke-Group -ProfileName $ProfileName -ProfilePath $profilePath -GroupName $groupName -GroupMeta $Global:GroupMetaStore[$groupName] -Manifest $g -Action "Assert"
          }
          catch {
            $Global:GroupMetaStore[$groupName].GroupInfo.Status = 'Aborted'
            Save-GlobalInfo
            Exit-WithError "[$ProfileName] Ha ocurrido un problema validando el grupo '$groupName': $_"
            continue
          }
          Show-Success -Message "[$GroupName] Grupo validado." -NoConsole
          $Global:GroupMetaStore[$groupName].GroupInfo.Status = 'Completed'
          Save-GlobalInfo
        }
      } while ($Global:AnyPolicyNotValidated -and $loopCount -lt $Global:Config.MaxValidationIterations)
      if ($Global:AnyPolicyNotValidated) {
        switch ($Global:Info.Action) {
          "Set" {
            Exit-WithError -Message "[$ProfileName] Se ha alcanzado el número máximo de iteraciones para validar ejecución del grupo, por lo que puede que haya políticas que no se hayan ajustado."
          }
          "Restore" {
            Exit-WithError -Message "[$ProfileName] Se ha alcanzado el número máximo de iteraciones para validar ejecución del grupo, por lo que puede que haya políticas que no se hayan restaurado."
          }
        }
        # When errors are not fatal, the profile is still completed: the error is reported at the end (exit code 3)
      }
    }

    if ($isRestore -and $markerWritten -and $Global:Info.AppliedChanges -eq 0) {
      try {
        if ($null -ne $previousMarker) {
          [System.IO.File]::WriteAllText($Global:PendingRestartPath, $previousMarker, [System.Text.UTF8Encoding]::new($false))
        }
        else {
          Remove-Item -LiteralPath $Global:PendingRestartPath -Force -ErrorAction Stop
        }
      }
      catch {
        Show-Warning "[$ProfileName] No se ha podido retirar el aviso de reinicio pendiente: $_" -NoConsole
      }
    }
  }

  # Save the profile status as completed
  $ProfileInfo.Status = 'Completed'
  Save-GlobalInfo
}

# Function to execute a group within a profile
function Invoke-Group {
  param (
    [Parameter(Mandatory = $true)]
    [string]$ProfileName,
    [Parameter(Mandatory = $true)]
    [string]$ProfilePath,
    [Parameter(Mandatory = $true)]
    [string]$GroupName,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$GroupMeta,
    [Parameter(Mandatory = $true)]
    [PSCustomObject]$Manifest,
    [Parameter(Mandatory = $true)]
    [ValidateSet('Initialize', 'Test', 'Backup', 'Set', 'Restore', 'Assert', 'RestorePending')]
    [string]$Action
  )

  if (-not $GroupMeta.Initialized -and $Action -ne "Initialize") {
    Show-Warning -Message "[$GroupName] El grupo no ha sido inicializado, por lo que no se ejecutará la acción." -NoConsole
    $GroupMeta.GroupInfo.Status = 'Aborted'
    Save-GlobalInfo
    return
  }

  # Checking what a restore would change is part of the planning: it does not change the status of the group
  if ($Action -ne "RestorePending") {
    $GroupMeta.GroupInfo.Status = $Action
    Save-GlobalInfo
  }

  switch ($Action) {
    "Initialize" {
      # The group exists in the shared catalog or among the profile's own policies
      if (-not (Test-SafeName $GroupName) -or -not (Test-PolicyGroup -ProfileName $ProfileName -GroupName $GroupName -ProfilePath $ProfilePath)) {
        if ($Global:Info.Action -eq "Restore") {
          # The group is in the backup but no longer in the profile: report its policies instead of ignoring them
          foreach ($policyName in @($Manifest.Policies)) {
            Add-ManualAction -GroupName $GroupName -PolicyName "$policyName" -Reason "El grupo ya no existe ni en el perfil ni en el catálogo de políticas, por lo que la política no se puede restaurar."
          }
          Show-Warning "[$GroupName] El grupo ya no existe ni en el perfil ni en el catálogo de políticas, por lo que sus políticas no se pueden restaurar."
          $GroupMeta.GroupInfo.Status = 'Skipped'
          $GroupMeta.ShouldExecute = $false
          Save-GlobalInfo
          return
        }
        Exit-WithError "[$GroupName] El grupo no existe ni en el perfil ni en el catálogo de políticas."
        return
      }

      $GroupMeta.ShouldExecute = $true

      # Check if group is enabled. A restore does not depend on the current configuration
      if ($Global:Info.Action -ne "Restore" -and -not $Global:Config.ScriptsEnabled[$ProfileName][$GroupName]) {
        $GroupMeta.GroupInfo.Status = 'Skipped'
        Write-Host ""
        Show-Info -Message "[$GroupName] Grupo no presente en la configuración. No se ejecutará." -NoConsole
        Save-GlobalInfo
        $GroupMeta.ShouldExecute = $false
        return
      }

      # Build the policy script list in the order defined by the manifest
      $policyScripts = New-Object System.Collections.Generic.List[object]
      $manifestPolicies = @()
      if ($Manifest -and $Manifest.Policies) { $manifestPolicies = @($Manifest.Policies) }
      foreach ($p in $manifestPolicies) {
        # The profile's own script, or the one of the shared catalog ($null if neither exists)
        $resolved = if (Test-SafeName "$p") { Resolve-PolicyScript -ProfileName $ProfileName -GroupName $GroupName -PolicyName "$p" -ProfilePath $ProfilePath } else { $null }
        $policyScripts.Add([PSCustomObject]@{ BaseName = $p; FullName = $(if ($resolved) { $resolved.Path } else { $null }) })
      }

      if ($Global:Info.Action -eq "Set" -or ($Global:Info.Action -eq "Test" -and $Global:Config.TestOnlyEnabled)) {
        # Check if all policies in the group are disabled
        $anyEnabled = $false
        foreach ($script in $policyScripts) {
          $policyName = $script.BaseName
          if ($Global:Config.ScriptsEnabled[$ProfileName][$GroupName][$policyName]) {
            $anyEnabled = $true
            break
          }
        }
        if (-not $anyEnabled) {
          $GroupMeta.GroupInfo.Status = 'Skipped'
          Show-Info -Message "[$GroupName] No se encontraron políticas habilitadas en el grupo."
          Save-GlobalInfo
          $GroupMeta.ShouldExecute = $false
          return
        }
      }

      # Backup file and object for this group's policies
      $GroupMeta.BackupFilePath = if ($Global:BackupFolderPath) { Join-Path $Global:BackupFolderPath "$GroupName.json" } else { $null }
      $GroupMeta.Backup = [ordered]@{}

      if ($Global:Info.Action -eq "Restore") {
        # Copy of the current state taken before restoring
        $GroupMeta.PreRestoreFilePath = if ($Global:PreRestoreFolderPath) { Join-Path $Global:PreRestoreFolderPath "$GroupName.json" } else { $null }
        $GroupMeta.PreRestoreBackup = [ordered]@{}

        # Load the backup file if it exists
        if ($GroupMeta.BackupFilePath -and (Test-Path -LiteralPath $GroupMeta.BackupFilePath)) {
          $loadedBackup = ConvertTo-HashtableRecursive (Get-Content -LiteralPath $GroupMeta.BackupFilePath -Raw -Encoding UTF8 | ConvertFrom-Json)
          if ($loadedBackup -isnot [System.Collections.IDictionary]) {
            throw "El archivo de respaldo del grupo no tiene un formato válido."
          }
          $GroupMeta.Backup = $loadedBackup
        }
        else {
          Show-Info -Message "[$GroupName] Omitiendo por no existir archivo de respaldo." -NoConsole
          $GroupMeta.GroupInfo.Status = 'Skipped'
          Save-GlobalInfo
          $GroupMeta.ShouldExecute = $false
          return
        }
      }

      # Load each script and store its $PolicyMeta object inside $Global:PolicyMetaStore
      $Global:PolicyMetaStore[$GroupName] = [ordered]@{}
      foreach ($script in $policyScripts) {
        try {
          # Object with policy's execution information
          $PolicyInfo = [PSCustomObject]@{
            Name   = $script.BaseName
            Status = 'Pending'
          }

          $GroupMeta.GroupInfo.Policies += $PolicyInfo
          $PolicyInfo.Status = 'Loading'
          Save-GlobalInfo

          # Skip if the policy is not enabled in the configuration or if the backup does not contain the policy
          if ($Global:Info.Action -eq "Test" -and $Global:Config.TestOnlyEnabled -and $Global:Config.ScriptsEnabled[$ProfileName][$GroupName][$PolicyInfo.Name] -ne $true) {
            $PolicyInfo.Status = 'Skipped'
            Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Política no habilitada en la configuración."
            Save-GlobalInfo
            continue
          }
          elseif ($Global:Info.Action -eq "Set" -and $Global:Config.ScriptsEnabled[$ProfileName][$GroupName][$PolicyInfo.Name] -ne $true) {
            $PolicyInfo.Status = 'Skipped'
            Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Política no habilitada en la configuración."
            Save-GlobalInfo
            continue
          }
          elseif ($Global:Info.Action -eq "Restore" -and -not $GroupMeta.Backup.Contains($PolicyInfo.Name)) {
            $PolicyInfo.Status = 'Skipped'
            Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Política no encontrada en el archivo de respaldo. No se restaurará."
            Save-GlobalInfo
            continue
          }
          elseif ($Global:Info.Action -eq "Restore" -and (-not (Test-SafeName $PolicyInfo.Name) -or -not $script.FullName)) {
            # The policy is in the backup but its script no longer exists: it cannot be restored, and must not be ignored silently
            $PolicyInfo.Status = 'Skipped'
            Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason "La política ya no existe ni en el perfil ni en el catálogo de políticas, por lo que no se puede restaurar."
            Show-Warning "[$GroupName] [$($PolicyInfo.Name)] La política ya no existe ni en el perfil ni en el catálogo de políticas, por lo que no se puede restaurar."
            continue
          }
          elseif (-not $script.FullName) {
            Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No se ha encontrado el archivo de la política ni en el perfil ni en el catálogo de políticas."
            continue
          }

          # Load the script using dot sourcing, this includes the $PolicyMeta object
          . $script.FullName

          # Validate the policy metadata
          Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Validando la estructura del objeto de metadatos de la política..." -NoConsole
          if (-not $PolicyMeta) {
            Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] El objeto de metadatos de la política no está definido."
            continue
          }
          elseif (-not ($PolicyInfo.Name -eq $PolicyMeta.Name)) {
            Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] El nombre de la política en el objeto de metadatos no coincide con el nombre del archivo."
            continue
          }
          elseif (-not $PolicyMeta.Type) {
            Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] El objeto de metadatos no tiene una clave 'Type' definida."
            continue
          }
          else {
            # Dynamically construct the template variable name based on $PolicyMeta.Type
            $dynamicTemplateName = "$($PolicyMeta.Type)PolicyMetaTemplate"

            # Retrieve the template variable
            if (-not (Get-Variable -Name $dynamicTemplateName -ErrorAction SilentlyContinue)) {
              Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] No se encontró la plantilla de metadatos para el tipo de política '$($PolicyMeta.Type)'."
              continue
            }

            $TypePolicyMetaTemplate = (Get-Variable -Name $dynamicTemplateName -ErrorAction Stop).Value

            if (-not (Test-ObjectStructure -Template $TypePolicyMetaTemplate -Target $PolicyMeta -AllowAdditionalProperties)) {
              Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] La estructura del objeto de metadatos de la política no es válida, para más información, consulta los registros."
              continue
            }
          }

          # Initialize properties if they don't exist
          if ($null -eq $PolicyMeta.Initialized) {
            $PolicyMeta | Add-Member -NotePropertyName Initialized -NotePropertyValue $false -Force
          }
          if ($null -eq $PolicyMeta.IsValid) {
            $PolicyMeta | Add-Member -NotePropertyName IsValid -NotePropertyValue $false -Force
          }
          if ($null -eq $PolicyMeta.CurrentValue) {
            $PolicyMeta | Add-Member -NotePropertyName CurrentValue -NotePropertyValue $null -Force
          }

          # Look for policy-specific invoke function
          $invokeFunction = "Invoke-$($PolicyMeta.Type)Policy"
          if (-not (Get-Command -Name $invokeFunction -ErrorAction SilentlyContinue)) {
            Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Tipo de política '$($PolicyMeta.Type)' no soportado."
            continue
          }

          $Global:PolicyMetaStore[$GroupName][$PolicyInfo.Name] = $PolicyMeta
          Remove-Variable -Name PolicyMeta -ErrorAction SilentlyContinue

          $PolicyInfo.Status = 'Loaded'
          Save-GlobalInfo
        }
        catch {
          $PolicyInfo.Status = 'Aborted'
          Save-GlobalInfo
          Exit-WithError "[$GroupName] Ha ocurrido un problema cargando la política '$($PolicyInfo.Name)': $_"
          continue
        }
      }
      $GroupMeta.Initialized = $true
    }
    "Test" {
      Show-Header1Line $GroupName.Replace('_', '.').ToLower()
      Show-TableHeader
    }
    "Backup" {
      # When restoring, the backup is a copy of the current state taken before restoring
      $backupTargetPath = if ($Global:Info.Action -eq "Restore") { $GroupMeta.PreRestoreFilePath } else { $GroupMeta.BackupFilePath }
      $backup = if ($Global:Info.Action -eq "Restore") { $GroupMeta.PreRestoreBackup } else { $GroupMeta.Backup }

      # Initialize backup file with empty JSON object
      try {
        $backupFile = [System.IO.File]::Open($backupTargetPath, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::Read)
        $backupFileWriter = [System.IO.StreamWriter]::new($backupFile, [System.Text.Encoding]::UTF8)
        $backupFileWriter.AutoFlush = $true
      }
      catch {
        Exit-WithError -Message "[$GroupName] No se ha podido crear el archivo de respaldo: $backupTargetPath. $_" -Code -2
      }
      Save-Backup
    }
    "Set" {
      Show-Header1Line $GroupName.Replace('_', '.').ToLower()
    }
    "Restore" {
      Show-Header1Line $GroupName.Replace('_', '.').ToLower()
    }
    "Assert" {}
    "RestorePending" {}
  }

  # Reset all policies' status
  foreach ($p in $Global:PolicyMetaStore[$GroupName].Keys) {
    $PolicyInfo = $GroupMeta.GroupInfo.Policies | Where-Object { $_.Name -eq $p }
    $PolicyInfo.Status = 'Pending'
  }
  Save-GlobalInfo

  # Perform the action for each policy
  foreach ($p in $Global:PolicyMetaStore[$GroupName].Keys) {
    try {
      $PolicyInfo = $GroupMeta.GroupInfo.Policies | Where-Object { $_.Name -eq $p }

      # Only the planned policies are shown, backed up, changed and validated
      if ($null -ne $GroupMeta.Planned -and $Action -in @("Test", "Backup", "Set", "Restore", "Assert") -and -not $GroupMeta.Planned.Contains($PolicyInfo.Name)) {
        if ($Action -ne "Test") {
          $skippedMeta = $Global:PolicyMetaStore[$GroupName][$PolicyInfo.Name]
          # When restoring, a policy that is not planned already has the value of the backup, unless the backup holds
          # no value that can be restored
          $PolicyInfo.Status = if ($Global:Info.Action -eq "Restore") {
            if ($skippedMeta.RestorePending -eq $false -and -not $skippedMeta.RestoreUnavailable) { 'Compliant' } else { 'Skipped' }
          }
          elseif ($skippedMeta.IsValid) { 'Compliant' } else { 'Skipped' }
        }
        continue
      }

      if (($Action -eq "Set" -or $Action -eq "Assert") -and -not $GroupMeta.Backup.Contains($PolicyInfo.Name)) {
        $PolicyInfo.Status = 'Skipped'
        Save-GlobalInfo
        Show-Warning "[$GroupName] [$($PolicyInfo.Name)] No se ha encontrado una copia de respaldo para esta política, por lo que no se ajustará."
        continue
      }

      $PolicyInfo.Status = 'Running'
      Save-GlobalInfo
      Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Ejecutando acción '$Action'..." -NoConsole

      if ($Global:PolicyMetaStore[$GroupName][$PolicyInfo.Name].Type -eq "Custom") {
        # Load custom functions, from the same script that defined the policy (the profile's own or the catalog's)
        $scriptPath = (Resolve-PolicyScript -ProfileName $ProfileName -GroupName $GroupName -PolicyName $PolicyInfo.Name -ProfilePath $ProfilePath).Path
        . $scriptPath
      }
      $PolicyMeta = $Global:PolicyMetaStore[$GroupName][$PolicyInfo.Name]

      $invokeFunction = "Invoke-$($PolicyMeta.Type)Policy"
      $policyBackup = if ($Action -eq "Backup" -and $Global:Info.Action -eq "Restore") { $GroupMeta.PreRestoreBackup } else { $GroupMeta.Backup }
      & $invokeFunction -GroupName $GroupName -PolicyInfo $PolicyInfo -PolicyMeta $PolicyMeta -Backup $policyBackup -Action $Action

      $PolicyInfo.Status = 'Completed'
      Save-GlobalInfo
      Show-Success "[$GroupName] [$($PolicyInfo.Name)] Política ejecutada." -NoConsole
    }
    catch {
      $PolicyInfo.Status = 'Aborted'
      Save-GlobalInfo
      Exit-WithError "[$GroupName] Ha ocurrido un problema ejecutando la política '$($PolicyInfo.Name)': $_"
      continue
    }
  }

  if ($Action -eq "Backup") {
    # Close backup file handles
    if ($backupFileWriter) {
      $backupFileWriter.Dispose()
    }
    if ($backupFile) {
      $backupFile.Close()
    }
    # If the backup is empty, remove the file
    if ($backup.Count -eq 0 -and $backupTargetPath) {
      Remove-Item -LiteralPath $backupTargetPath -ErrorAction SilentlyContinue
    }
  }
}