###############################################################################
# WU_AU_ScheduledInstallTime.psd1
# Windows Update: hora de la instalación programada
###############################################################################

@{
  Name             = 'WU_AU_ScheduledInstallTime'
  Description      = 'Windows Update: hora de la instalación programada'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.4'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\Windowsupdate\AU'
  Property         = 'ScheduledInstallTime'
  ValueKind        = 'DWord'
  ExpectedValue    = 4
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(4)
  Reference        = 'CCN-STIC-599AB25 7.7.2'
  Source           = 'Guía'
}
