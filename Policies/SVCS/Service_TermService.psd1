###############################################################################
# Service_TermService.psd1
# Servicios de Escritorio remoto (TermService)
###############################################################################

@{
  Name          = 'Service_TermService'
  Description   = 'Servicios de Escritorio remoto (TermService)'
  Type          = 'Service'
  EnsMeasure    = 'op.acc.4'
  ServiceName   = 'TermService'
  ExpectedValue = 'Disabled'
  AccessRisk    = 'RemoteDesktop'
}
