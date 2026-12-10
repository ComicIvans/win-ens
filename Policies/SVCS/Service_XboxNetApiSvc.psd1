###############################################################################
# Service_XboxNetApiSvc.psd1
# Servicio de red de Xbox Live (XboxNetApiSvc)
###############################################################################

@{
  Name          = 'Service_XboxNetApiSvc'
  Description   = 'Servicio de red de Xbox Live (XboxNetApiSvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'XboxNetApiSvc'
  ExpectedValue = 'Disabled'
}
