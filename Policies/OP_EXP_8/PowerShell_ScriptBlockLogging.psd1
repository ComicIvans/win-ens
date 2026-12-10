###############################################################################
# PowerShell_ScriptBlockLogging.psd1
# PowerShell: activar el registro de bloques de script
###############################################################################

# Group policy of Windows PowerShell 5.1 (PowerShell 7 reads it only when its own policy uses the Windows PowerShell
# setting). The script blocks are written to the event log Microsoft-Windows-PowerShell/Operational (event 4104).

@{
  Name             = 'PowerShell_ScriptBlockLogging'
  Description      = 'PowerShell: activar el registro de bloques de script'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.8'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging'
  Property         = 'EnableScriptBlockLogging'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'Microsoft: about_Logging_Windows'
  Source           = 'Extensión'
}
