###############################################################################
# Service_WwanSvc.psd1
# Configuración automática de WWAN (WwanSvc)
###############################################################################

@{
  Name          = 'Service_WwanSvc'
  Description   = 'Configuración automática de WWAN (WwanSvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'WwanSvc'
  ExpectedValue = 'Disabled'
  AccessRisk    = 'MobileBroadband'
}
