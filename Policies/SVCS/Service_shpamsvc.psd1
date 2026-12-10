###############################################################################
# Service_shpamsvc.psd1
# Administrador de cuentas de PC compartido (shpamsvc)
###############################################################################

@{
  Name          = 'Service_shpamsvc'
  Description   = 'Administrador de cuentas de PC compartido (shpamsvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'shpamsvc'
  ExpectedValue = 'Disabled'
  Reference     = 'CCN-STIC-599AB25 7.2.2'
  Source        = 'Guía'
}
