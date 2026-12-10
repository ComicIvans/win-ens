###############################################################################
# WU_AU_ScheduledInstallSecondWeek.psd1
# Windows Update: instalar en la segunda semana del mes
###############################################################################

@{
  Name             = 'WU_AU_ScheduledInstallSecondWeek'
  Description      = 'Windows Update: instalar en la segunda semana del mes'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.4'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\Windowsupdate\AU'
  Property         = 'ScheduledInstallSecondWeek'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.7.2'
  Source           = 'Guía'
}
