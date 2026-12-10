###############################################################################
# Service_icssvc.psd1
# Servicio de zona con cobertura inalámbrica móvil de Windows (icssvc)
###############################################################################

@{
  Name          = 'Service_icssvc'
  Description   = 'Servicio de zona con cobertura inalámbrica móvil de Windows (icssvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'icssvc'
  ExpectedValue = 'Disabled'
}
