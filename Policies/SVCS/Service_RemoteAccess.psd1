###############################################################################
# Service_RemoteAccess.psd1
# Enrutamiento y acceso remoto (RemoteAccess)
###############################################################################

@{
  Name          = 'Service_RemoteAccess'
  Description   = 'Enrutamiento y acceso remoto (RemoteAccess)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'RemoteAccess'
  ExpectedValue = 'Disabled'
  Reference     = 'CCN-STIC-599AB25 7.2.2'
  Source        = 'Guía'
}
