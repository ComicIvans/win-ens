###############################################################################
# Service_WMPNetworkSvc.psd1
# Servicio de uso compartido de red del Reproductor de Windows Media (WMPNetworkSvc)
###############################################################################

@{
  Name          = 'Service_WMPNetworkSvc'
  Description   = 'Servicio de uso compartido de red del Reproductor de Windows Media (WMPNetworkSvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'WMPNetworkSvc'
  ExpectedValue = 'Disabled'
}
