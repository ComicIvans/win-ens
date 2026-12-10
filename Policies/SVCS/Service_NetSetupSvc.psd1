###############################################################################
# Service_NetSetupSvc.psd1
# Servicio de configuración de red (NetSetupSvc)
###############################################################################

@{
  Name          = 'Service_NetSetupSvc'
  Description   = 'Servicio de configuración de red (NetSetupSvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.4'
  ServiceName   = 'NetSetupSvc'
  ExpectedValue = 'Manual'
  Reference     = 'CCN-STIC-599AB25 7.7.2'
  Source        = 'Guía'
}
