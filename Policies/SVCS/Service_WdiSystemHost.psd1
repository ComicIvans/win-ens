###############################################################################
# Service_WdiSystemHost.psd1
# Host de sistema de diagnóstico (WdiSystemHost)
###############################################################################

@{
  Name          = 'Service_WdiSystemHost'
  Description   = 'Host de sistema de diagnóstico (WdiSystemHost)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'WdiSystemHost'
  ExpectedValue = 'Disabled'
}
