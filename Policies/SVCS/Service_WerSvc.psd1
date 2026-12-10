###############################################################################
# Service_WerSvc.psd1
# Servicio Informe de errores de Windows (WerSvc)
###############################################################################

@{
  Name          = 'Service_WerSvc'
  Description   = 'Servicio Informe de errores de Windows (WerSvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'WerSvc'
  ExpectedValue = 'Disabled'
}
