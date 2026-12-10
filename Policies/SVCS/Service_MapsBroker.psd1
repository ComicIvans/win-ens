###############################################################################
# Service_MapsBroker.psd1
# Administrador de mapas descargados (MapsBroker)
###############################################################################

@{
  Name          = 'Service_MapsBroker'
  Description   = 'Administrador de mapas descargados (MapsBroker)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'MapsBroker'
  ExpectedValue = 'Disabled'
}
