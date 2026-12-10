###############################################################################
# WU_AU_AUOptions.psd1
# Windows Update: modo de las actualizaciones automáticas (descarga e
# instalación programada)
###############################################################################

@{
  Name             = 'WU_AU_AUOptions'
  Description      = 'Windows Update: modo de las actualizaciones automáticas (descarga e instalación programada)'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.4'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\Windowsupdate\AU'
  Property         = 'AUOptions'
  ValueKind        = 'DWord'
  ExpectedValue    = 4
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(4)
  Reference        = 'CCN-STIC-599AB25 7.7.2'
  Source           = 'Guía'
}
