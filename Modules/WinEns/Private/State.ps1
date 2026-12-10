###############################################################################
# State.ps1
# State of an execution of the tool. It lives in the module scope ($script:), so
# that nothing is left behind in the global scope of the PowerShell session
###############################################################################

# Resets the state of the module. It is called when the module is loaded and at the start of every execution, so
# that one execution never sees the values of a previous one in the same session
function Reset-WinEnsState {
  # General execution information, saved to the run JSON (Save-GlobalInfo)
  $script:Info = $null
  # Configuration loaded from config.json
  $script:Config = $null
  # Options received by Invoke-WinEns (Action, ProfileName, BackupName, ConfigFile, Quiet, WhatIf = -Simulate, Force)
  $script:Cli = [PSCustomObject]@{
    Action      = ''
    ProfileName = ''
    BackupName  = ''
    ConfigFile  = 'config.json'
    Quiet       = $false
    WhatIf      = $false
    Force       = $false
  }
  # Folders and files of this execution. $script:PendingRestartPath is the variable the module reads; Paths.PendingRestart
  # holds the same path (Invoke-WinEns sets both)
  $script:Paths = [PSCustomObject]@{
    LogsFolder     = $null
    BackupsFolder  = $null
    PendingRestart = $null
  }
  # Temporary folder of this execution (Temp\<timestamp>_<PID>): only this folder is removed at the end, never the
  # temporary files of another execution
  $script:TempFolder = $null
  $script:PendingRestartPath = $null
  # Open file streams and writers
  $script:LogFile = $null
  $script:LogWriter = $null
  $script:InfoFile = $null
  $script:InfoWriter = $null
  $script:ResultsFile = $null
  $script:ResultsWriter = $null
  # Backups of the current profile execution
  $script:BackupFolderPath = $null
  $script:PreRestoreFolderPath = $null
  # Metadata of the groups and policies of the current profile
  $script:GroupMetaStore = [ordered]@{}
  $script:PolicyMetaStore = [ordered]@{}
  # Cached export of the local security policy
  $script:SecpolLines = $null
  # Cached 'auditpol /backup' lines (Policy.AuditSubcategory.ps1)
  $script:AuditPolicyLines = $null
  # Set by the Assert actions when a policy still does not have the expected value
  $script:AnyPolicyNotValidated = $false
  # Console layout
  $script:MaxLineLength = 0
  $script:ExpectedColWidth = 0
  $script:CurrentColWidth = 0
  # Action of a profile whose start was written to the Windows Event Log ($null when there is none): its end event is
  # written when the execution ends (Write-WinEnsRunEndEvent)
  $script:EventLogRun = $null
  # Named mutex held by the running execution (Lock-WinEnsRun), so that two executions never overlap
  $script:RunMutex = $null
}

# Returns the root folder of the tool (the one that contains Main.ps1, Policies and Profiles)
function Get-WinEnsRoot {
  return $script:RepoRoot
}
