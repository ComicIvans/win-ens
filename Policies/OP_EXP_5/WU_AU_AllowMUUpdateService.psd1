###############################################################################
# WU_AU_AllowMUUpdateService.psd1
# Windows Update: recibir también actualizaciones de otros productos de
# Microsoft
###############################################################################

@{
  Name             = 'WU_AU_AllowMUUpdateService'
  Description      = 'Windows Update: recibir también actualizaciones de otros productos de Microsoft'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.4'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\Windowsupdate\AU'
  Property         = 'AllowMUUpdateService'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.7.2'
  Source           = 'Guía'
}
