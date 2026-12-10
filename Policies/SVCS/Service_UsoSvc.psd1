###############################################################################
# Service_UsoSvc.psd1
# Servicio orquestador de actualizaciones (UsoSvc)
###############################################################################

@{
  Name          = 'Service_UsoSvc'
  Description   = 'Servicio orquestador de actualizaciones (UsoSvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.4'
  ServiceName   = 'UsoSvc'
  ExpectedValue = 'Automatic'
}
