###############################################################################
# Service_SecurityHealthService.psd1
# Servicio de Seguridad de Windows (SecurityHealthService)
###############################################################################

@{
  Name          = 'Service_SecurityHealthService'
  Description   = 'Servicio de Seguridad de Windows (SecurityHealthService)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.6'
  ServiceName   = 'SecurityHealthService'
  ExpectedValue = 'Manual'
  Reference     = 'CCN-STIC-599AB25 7.8.2'
  Source        = 'Guía'
}
