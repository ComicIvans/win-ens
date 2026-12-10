###############################################################################
# NetServer_AutoDisconnect.psd1
# Servidor de red Microsoft: tiempo de inactividad requerido antes de suspender
# la sesión
###############################################################################

@{
  Name             = 'NetServer_AutoDisconnect'
  Description      = 'Servidor de red Microsoft: tiempo de inactividad requerido antes de suspender la sesión'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.2'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters'
  Property         = 'AutoDisconnect'
  ExpectedValue    = 15
  ValueKind        = 'DWord'
  ComparisonMethod = 'LessOrEqual'
  MinimumValue     = 0
}
