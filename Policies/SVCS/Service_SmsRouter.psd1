###############################################################################
# Service_SmsRouter.psd1
# Servicio enrutador de SMS de Microsoft Windows. (SmsRouter)
###############################################################################

@{
  Name          = 'Service_SmsRouter'
  Description   = 'Servicio enrutador de SMS de Microsoft Windows. (SmsRouter)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'SmsRouter'
  ExpectedValue = 'Disabled'
}
