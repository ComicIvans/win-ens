###############################################################################
# Service_StorSvc.psd1
# Servicio de almacenamiento (StorSvc)
###############################################################################

@{
  Name          = 'Service_StorSvc'
  Description   = 'Servicio de almacenamiento (StorSvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'StorSvc'
  ExpectedValue = 'Automatic'
}
