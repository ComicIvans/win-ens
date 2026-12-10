###############################################################################
# Service_RemoteRegistry.psd1
# Registro remoto (RemoteRegistry)
###############################################################################

@{
  Name          = 'Service_RemoteRegistry'
  Description   = 'Registro remoto (RemoteRegistry)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'RemoteRegistry'
  ExpectedValue = 'Disabled'
  Reference     = 'CCN-STIC-599AB25 7.2.2'
  Source        = 'Guía'
}
