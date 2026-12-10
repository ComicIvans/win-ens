###############################################################################
# WU_AU_AutomaticMaintenanceEnabled.psd1
# Windows Update: instalar las actualizaciones durante el mantenimiento
# automático
###############################################################################

@{
  Name             = 'WU_AU_AutomaticMaintenanceEnabled'
  Description      = 'Windows Update: instalar las actualizaciones durante el mantenimiento automático'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.4'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\Windowsupdate\AU'
  Property         = 'AutomaticMaintenanceEnabled'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.7.2'
  Source           = 'Guía'
}
