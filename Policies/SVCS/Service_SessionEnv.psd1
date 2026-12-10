###############################################################################
# Service_SessionEnv.psd1
# Configuración de Escritorio remoto (SessionEnv)
###############################################################################

@{
  Name          = 'Service_SessionEnv'
  Description   = 'Configuración de Escritorio remoto (SessionEnv)'
  Type          = 'Service'
  EnsMeasure    = 'op.acc.4'
  ServiceName   = 'SessionEnv'
  ExpectedValue = 'Disabled'
  AccessRisk    = 'RemoteDesktop'
}
