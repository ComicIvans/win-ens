###############################################################################
# Service_upnphost.psd1
# Dispositivo host de UPnP (upnphost)
###############################################################################

@{
  Name          = 'Service_upnphost'
  Description   = 'Dispositivo host de UPnP (upnphost)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'upnphost'
  ExpectedValue = 'Automatic'
}
