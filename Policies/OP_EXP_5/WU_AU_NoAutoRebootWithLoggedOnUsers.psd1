###############################################################################
# WU_AU_NoAutoRebootWithLoggedOnUsers.psd1
# Windows Update: no reiniciar automáticamente con usuarios conectados
###############################################################################

@{
  Name             = 'WU_AU_NoAutoRebootWithLoggedOnUsers'
  Description      = 'Windows Update: no reiniciar automáticamente con usuarios conectados'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.4'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\Windowsupdate\AU'
  Property         = 'NoAutoRebootWithLoggedOnUsers'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.7.2'
  Source           = 'Guía'
}
