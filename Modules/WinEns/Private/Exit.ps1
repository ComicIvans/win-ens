###############################################################################
# Exit.ps1
# End of an execution. The module never calls 'exit': it throws an error with the
# identifier 'WinEns.Exit' and the exit code, and only Main.ps1 turns it into the
# exit code of the process. This keeps the module testable
###############################################################################

# Identifier of the error that ends an execution
$script:WinEnsExitErrorId = 'WinEns.Exit'

# True if an error record is the end of an execution (thrown by Exit-WinEnsRun). Every catch block that can receive
# it must rethrow it before handling other errors:
#   catch { if (Test-WinEnsExit $_) { throw }; ... }
function Test-WinEnsExit {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$ErrorRecord
  )
  return ($ErrorRecord -is [System.Management.Automation.ErrorRecord] -and "$($ErrorRecord.FullyQualifiedErrorId)" -like "$($script:WinEnsExitErrorId)*")
}

# Returns the exit code carried by an error thrown by Exit-WinEnsRun
function Get-WinEnsExitCode {
  param(
    [Parameter(Mandatory = $true)]
    [System.Management.Automation.ErrorRecord]$ErrorRecord
  )
  $code = 1
  if ([int]::TryParse("$($ErrorRecord.TargetObject)", [ref]$code)) { return $code }
  return 1
}

# Closes the files of the execution and removes its temporary files
function Close-WinEnsRun {
  foreach ($name in @('LogWriter', 'InfoWriter', 'ResultsWriter')) {
    $writer = Get-Variable -Name $name -Scope Script -ValueOnly -ErrorAction SilentlyContinue
    if ($writer) {
      try { $writer.Dispose() } catch { Write-Verbose "No se ha podido cerrar ${name}: $_" }
      Set-Variable -Name $name -Scope Script -Value $null
    }
  }
  foreach ($name in @('LogFile', 'InfoFile', 'ResultsFile')) {
    $file = Get-Variable -Name $name -Scope Script -ValueOnly -ErrorAction SilentlyContinue
    if ($file) {
      try { $file.Close() } catch { Write-Verbose "No se ha podido cerrar ${name}: $_" }
      Set-Variable -Name $name -Scope Script -Value $null
    }
  }
  if ($script:TempFolder -and (Test-Path -LiteralPath $script:TempFolder)) {
    Remove-Item -LiteralPath $script:TempFolder -Recurse -Force -ErrorAction SilentlyContinue
  }
}

# Shows an error and ends the execution (same behaviour as in version 2.0.0):
#   -Code -1: the error is not logged nor saved to the run JSON (the logs could not be created)
#   -Code -2: the error is always fatal, even when StopOnProfileError is disabled
#   otherwise, while a profile is running and StopOnProfileError is disabled, the error is recorded in
#   Info.Error and the function returns, so that the execution continues
# Negative codes are internal markers: the process exits with 1. The open backup file of a group is closed (and
# removed if it holds no policy) before the empty backup folders are removed, as in version 2.0.0
function Exit-WithError {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Message,
    [Parameter()]
    [int]$Code = 1
  )
  # The members of Info are read with Get-PropertyValue and Error is added if missing (StrictMode): the tests build
  # partial Info objects, and every exit path goes through this function
  $profileInfo = Get-PropertyValue $script:Info 'Profile'
  if ($Code -eq -1) {
    Show-Error $Message -NoLog
  }
  elseif ($Code -ne -2 -and $script:Config -and -not (Get-PropertyValue $script:Config 'StopOnProfileError') -and $profileInfo) {
    $errors = Get-PropertyValue $script:Info 'Error'
    Set-WinEnsInfoError -Value (@(@($errors) | Where-Object { $_ }) + @($Message))
    Save-GlobalInfo
    Show-Error $Message
    return
  }
  else {
    if ($script:Info) {
      # Info.Error is always a list: the fatal error is added to the non-fatal ones recorded before it
      $errors = Get-PropertyValue $script:Info 'Error'
      Set-WinEnsInfoError -Value (@(@($errors) | Where-Object { $_ }) + @($Message))
      Save-GlobalInfo
    }
    Show-Error $Message
  }

  # Close the backup file a group may have open (Close-GroupBackupFile never logs nor throws), so that the folder
  # check below does not keep a folder that only holds an empty file
  if ($script:GroupMetaStore) {
    foreach ($groupMeta in @($script:GroupMetaStore.Values)) {
      if ($groupMeta) { Close-GroupBackupFile -GroupMeta $groupMeta }
    }
  }

  # If exited while executing a profile, remove the backup folders that were created and hold no policy. The folder
  # being restored is never touched
  if ($profileInfo -and (Get-PropertyValue $profileInfo 'Status') -ne 'Completed') {
    if ((Get-PropertyValue $script:Info 'Action') -eq 'Set') {
      Remove-EmptyBackupFolder -FolderPath $script:BackupFolderPath
    }
    Remove-EmptyBackupFolder -FolderPath $script:PreRestoreFolderPath
  }
  Exit-WinEnsRun -Code $(if ($Code -lt 1) { 1 } else { $Code })
}

# Sets Info.Error, adding the member when the Info object does not have it
function Set-WinEnsInfoError {
  param(
    [Parameter()]
    [AllowNull()]
    [object]$Value
  )
  if ($null -eq $script:Info) { return }
  if (Test-HasProperty $script:Info 'Error') { $script:Info.Error = $Value }
  else { $script:Info | Add-Member -NotePropertyName Error -NotePropertyValue $Value -Force }
}

# Ends the execution with an exit code: writes the end event of the action to the Windows Event Log (only if its start
# was written), closes its files and throws the 'WinEns.Exit' error that Main.ps1 turns into the exit code of the
# process (Main.ps1 also waits for Enter in an interactive session, unless -Quiet is used)
function Exit-WinEnsRun {
  param(
    [Parameter()]
    [int]$Code = 0
  )
  Write-WinEnsRunEndEvent -Code $Code
  Close-WinEnsRun
  $exception = [System.Exception]::new("Fin de la ejecución (código $Code).")
  $record = [System.Management.Automation.ErrorRecord]::new($exception, $script:WinEnsExitErrorId, [System.Management.Automation.ErrorCategory]::NotSpecified, $Code)
  throw $record
}

# Name of the mutex that prevents two executions of the tool at the same time (in any session of the computer)
$script:WinEnsMutexName = 'Global\win-ens'

# Takes the mutex of the tool. Returns $false if another execution holds it. A mutex abandoned by an execution that
# ended abruptly is taken as well
function Lock-WinEnsRun {
  param(
    [Parameter()]
    [string]$Name = $script:WinEnsMutexName
  )
  if ($script:RunMutex) { return $true }
  $mutex = [System.Threading.Mutex]::new($false, $Name)
  $acquired = $false
  try {
    $acquired = $mutex.WaitOne(0)
  }
  catch {
    # The exception of a .NET method arrives wrapped (MethodInvocationException): its inner exceptions are checked
    $exception = $_.Exception
    while ($exception -and $exception -isnot [System.Threading.AbandonedMutexException]) { $exception = $exception.InnerException }
    if (-not $exception) {
      $mutex.Dispose()
      throw
    }
    $acquired = $true
  }
  if (-not $acquired) {
    $mutex.Dispose()
    return $false
  }
  $script:RunMutex = $mutex
  return $true
}

# Releases the mutex of the tool, if this execution holds it
function Unlock-WinEnsRun {
  if (-not $script:RunMutex) { return }
  try { $script:RunMutex.ReleaseMutex() } catch { Write-Verbose "No se ha podido liberar el mutex de la ejecución: $_" }
  try { $script:RunMutex.Dispose() } catch { Write-Verbose "No se ha podido cerrar el mutex de la ejecución: $_" }
  $script:RunMutex = $null
}

# Closes an execution that did not end through Exit-WinEnsRun (an unexpected error or Ctrl+C): a profile that was
# still running is recorded as 'Interrupted', the end event is written and the files are closed. It never throws, so
# that it can run in a 'finally' block without hiding the original error
function Close-InterruptedWinEnsRun {
  param(
    [Parameter()]
    [string]$Reason = 'La ejecución se ha interrumpido.'
  )
  # Exit-WinEnsRun closes the files: if they are still open, the execution did not end normally
  if (-not ($script:LogWriter -or $script:InfoWriter)) { return }
  try {
    $profileInfo = Get-PropertyValue $script:Info 'Profile'
    if ($profileInfo -and (Get-PropertyValue $profileInfo 'Status') -eq 'Running') {
      $profileInfo.Status = 'Interrupted'
    }
    if ($script:Info) {
      $errors = Get-PropertyValue $script:Info 'Error'
      Set-WinEnsInfoError -Value (@(@($errors) | Where-Object { $_ }) + @($Reason))
      Save-GlobalInfo
    }
    Show-Error $Reason -NoConsole
  }
  catch {
    Write-Verbose "No se ha podido registrar la interrupción de la ejecución: $_"
  }
  try { Write-WinEnsRunEndEvent -Code 1 -Result 'Interrumpida' } catch { Write-Verbose "No se ha podido escribir el evento de fin: $_" }
  try { Close-WinEnsRun } catch { Write-Verbose "No se han podido cerrar los archivos de la ejecución: $_" }
}
