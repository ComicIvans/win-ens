###############################################################################
# Service_wcncsvc.psd1
# Registrador de configuración de Windows Connect Now (wcncsvc)
###############################################################################

@{
  Name          = 'Service_wcncsvc'
  Description   = 'Registrador de configuración de Windows Connect Now (wcncsvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'wcncsvc'
  ExpectedValue = 'Disabled'
}
