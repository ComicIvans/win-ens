###############################################################################
# Service_cloudidsvc.psd1
# Servicio de identidad en la nube de Microsoft (cloudidsvc)
###############################################################################

@{
  Name          = 'Service_cloudidsvc'
  Description   = 'Servicio de identidad en la nube de Microsoft (cloudidsvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'cloudidsvc'
  ExpectedValue = 'Disabled'
  AccessRisk    = 'MicrosoftAccount'
}
