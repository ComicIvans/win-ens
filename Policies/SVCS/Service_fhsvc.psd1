###############################################################################
# Service_fhsvc.psd1
# Servicio de historial de archivos (fhsvc)
###############################################################################

@{
  Name          = 'Service_fhsvc'
  Description   = 'Servicio de historial de archivos (fhsvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'fhsvc'
  ExpectedValue = 'Disabled'
}
