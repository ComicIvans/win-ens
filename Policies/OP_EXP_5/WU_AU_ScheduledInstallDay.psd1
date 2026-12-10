###############################################################################
# WU_AU_ScheduledInstallDay.psd1
# Windows Update: día de la instalación programada
###############################################################################

@{
  Name             = 'WU_AU_ScheduledInstallDay'
  Description      = 'Windows Update: día de la instalación programada'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.4'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\Windowsupdate\AU'
  Property         = 'ScheduledInstallDay'
  ValueKind        = 'DWord'
  ExpectedValue    = 2
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(2)
  Reference        = 'CCN-STIC-599AB25 7.7.2'
  Source           = 'Guía'
}
