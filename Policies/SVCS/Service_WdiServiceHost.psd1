###############################################################################
# Service_WdiServiceHost.psd1
# Host del servicio de diagnóstico (WdiServiceHost)
###############################################################################

@{
  Name          = 'Service_WdiServiceHost'
  Description   = 'Host del servicio de diagnóstico (WdiServiceHost)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'WdiServiceHost'
  ExpectedValue = 'Disabled'
}
