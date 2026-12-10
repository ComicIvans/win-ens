###############################################################################
# Service_wlidsvc.psd1
# Ayudante para el inicio de sesión de cuenta Microsoft (wlidsvc)
###############################################################################

@{
  Name          = 'Service_wlidsvc'
  Description   = 'Ayudante para el inicio de sesión de cuenta Microsoft (wlidsvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'wlidsvc'
  ExpectedValue = 'Disabled'
  AccessRisk    = 'MicrosoftAccount'
}
