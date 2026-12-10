###############################################################################
# Network_AnonNamedPipes.psd1
# Acceso a redes: canalizaciones con nombre accesibles anónimamente
###############################################################################

@{
  Name             = 'Network_AnonNamedPipes'
  Description      = 'Acceso a redes: canalizaciones con nombre accesibles anónimamente'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.2'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters'
  Property         = 'NullSessionPipes'
  ExpectedValue    = @()
  ValueKind        = 'MultiString'
  ComparisonMethod = 'ExactSet'
}
