###############################################################################
# Service_SharedAccess.psd1
# Conexión compartida a Internet (ICS) (SharedAccess)
###############################################################################

@{
  Name          = 'Service_SharedAccess'
  Description   = 'Conexión compartida a Internet (ICS) (SharedAccess)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'SharedAccess'
  ExpectedValue = 'Disabled'
}
