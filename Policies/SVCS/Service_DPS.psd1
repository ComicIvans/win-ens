###############################################################################
# Service_DPS.psd1
# Servicio de directivas de diagnóstico (DPS)
###############################################################################

@{
  Name          = 'Service_DPS'
  Description   = 'Servicio de directivas de diagnóstico (DPS)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'DPS'
  ExpectedValue = 'Disabled'
}
