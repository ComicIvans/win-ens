###############################################################################
# Service_RasMan.psd1
# Administrador de conexiones de acceso remoto (RasMan)
###############################################################################

@{
  Name          = 'Service_RasMan'
  Description   = 'Administrador de conexiones de acceso remoto (RasMan)'
  Type          = 'Service'
  EnsMeasure    = 'op.acc.4'
  ServiceName   = 'RasMan'
  ExpectedValue = 'Automatic'
}
