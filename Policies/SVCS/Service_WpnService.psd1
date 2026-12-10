###############################################################################
# Service_WpnService.psd1
# Servicio del sistema de notificaciones de inserción de Windows (WpnService)
###############################################################################

@{
  Name          = 'Service_WpnService'
  Description   = 'Servicio del sistema de notificaciones de inserción de Windows (WpnService)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'WpnService'
  ExpectedValue = 'Automatic'
}
