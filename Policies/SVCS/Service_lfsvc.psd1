###############################################################################
# Service_lfsvc.psd1
# Servicio de geolocalización (lfsvc)
###############################################################################

@{
  Name          = 'Service_lfsvc'
  Description   = 'Servicio de geolocalización (lfsvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'lfsvc'
  ExpectedValue = 'Disabled'
  Reference     = 'CCN-STIC-599AB25 7.2.2'
  Source        = 'Guía'
}
