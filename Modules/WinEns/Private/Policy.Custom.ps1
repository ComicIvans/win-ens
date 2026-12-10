###############################################################################
# Policy.Custom.ps1
# Execution of Custom policies
###############################################################################

# Handles the execution of custom policies
# $Backup is the backup the action reads or writes: during the Backup action of a restore it is the copy taken before
# the restore (PreRestoreBackup). $SourceBackup is always the backup of the group (the one being restored during a
# restore); when it is not given, it is read from the group's metadata ($script:GroupMetaStore)
function Invoke-CustomPolicy {
  # $Backup and $SourceBackup are read by the functions of the custom policy (Backup-Policy, Restore-Policy...),
  # through dynamic scope
  [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', 'Backup')]
  [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', 'SourceBackup')]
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
    [string]$Action,
    [Parameter()]
    [AllowNull()]
    [System.Collections.IDictionary]$SourceBackup
  )

  if (-not $PSBoundParameters.ContainsKey('SourceBackup')) {
    $groupBackup = Get-PropertyValue $script:GroupMetaStore[$GroupName] 'Backup'
    $SourceBackup = if ($groupBackup -is [System.Collections.IDictionary]) { $groupBackup } else { $Backup }
  }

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
        if (Test-WinEnsExit $_) { throw }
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
        if (Test-WinEnsExit $_) { throw }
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
        if (Test-WinEnsExit $_) { throw }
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
          if (Test-WinEnsExit $_) { throw }
          Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Error al ajustar la política: $_"
          return
        }
        # Success is only reported once the policy has been read again. Assert-Policy re-runs Initialize-Policy, which
        # may also update RequiresManualAction, so that flag is read afterwards
        $confirmed = $false
        try {
          $confirmed = [bool](Assert-Policy)
        }
        catch {
          if (Test-WinEnsExit $_) { throw }
          Show-Warning "[$GroupName] [$($PolicyInfo.Name)] No se ha podido comprobar el ajuste: $_" -NoConsole
        }
        if (Get-PropertyValue $PolicyMeta 'RequiresManualAction') {
          # The tool cannot (or must not) adjust this policy by itself
          $manualActionReason = Get-PropertyValue $PolicyMeta 'ManualActionReason'
          Show-Warning "[$GroupName] [$($PolicyInfo.Name)] Requiere una acción manual: $manualActionReason"
          Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason "$manualActionReason"
        }
        elseif ($confirmed) {
          Show-Success "[$GroupName] [$($PolicyInfo.Name)] Política ajustada correctamente."
        }
        else {
          Show-Warning "[$GroupName] [$($PolicyInfo.Name)] No se ha podido confirmar el ajuste; se revisará en la validación."
        }
      }
    }
    "Restore" {
      if (Assert-Policy) {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] La política ya tenía el valor original. No se realizará ninguna acción."
      }
      else {
        Show-Info -Message "[$GroupName] [$($PolicyInfo.Name)] Restaurando copia de respaldo..." -NoConsole
        Register-AppliedChange
        try {
          Restore-Policy
        }
        catch {
          if (Test-WinEnsExit $_) { throw }
          Exit-WithError "[$GroupName] [$($PolicyInfo.Name)] Error al restaurar la política: $_"
          return
        }
        Show-Success "[$GroupName] [$($PolicyInfo.Name)] Copia de respaldo restaurada correctamente."
      }
    }
    "RestorePending" {
      # Assert-Policy may set RestoreUnavailable when the backup holds no value that can be restored
      $PolicyMeta | Add-Member -NotePropertyName RestoreUnavailable -NotePropertyValue $false -Force
      $PolicyMeta | Add-Member -NotePropertyName RestoreUnavailableReason -NotePropertyValue $null -Force
      $pending = -not (Assert-Policy)
      $restoreArgs = @{ GroupName = $GroupName; PolicyInfo = $PolicyInfo; PolicyMeta = $PolicyMeta; Pending = $pending; Unavailable = [bool]$PolicyMeta.RestoreUnavailable }
      if ($PolicyMeta.RestoreUnavailableReason) { $restoreArgs.Reason = "$($PolicyMeta.RestoreUnavailableReason)" }
      Set-PolicyRestorePending @restoreArgs
    }
    "Assert" {
      if (-not (Assert-Policy)) {
        if ((Get-PropertyValue $script:Info 'Action') -eq "Set" -and (Get-PropertyValue $PolicyMeta 'RequiresManualAction')) {
          # Retrying would not change anything: the policy is reported as pending at the end
          Add-ManualAction -GroupName $GroupName -PolicyName $PolicyInfo.Name -Reason "$(Get-PropertyValue $PolicyMeta 'ManualActionReason')"
        }
        else {
          $script:AnyPolicyNotValidated = $true
          switch (Get-PropertyValue $script:Info 'Action') {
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
