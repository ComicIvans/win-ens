###############################################################################
# Service_TroubleshootingSvc.psd1
# Servicio de solución de problemas recomendado (TroubleshootingSvc)
###############################################################################

@{
  Name          = 'Service_TroubleshootingSvc'
  Description   = 'Servicio de solución de problemas recomendado (TroubleshootingSvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'TroubleshootingSvc'
  ExpectedValue = 'Disabled'
}
