###############################################################################
# Service_NlaSvc.psd1
# Reconocimiento de ubicación de red (NlaSvc)
###############################################################################

@{
  Name          = 'Service_NlaSvc'
  Description   = 'Reconocimiento de ubicación de red (NlaSvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'NlaSvc'
  ExpectedValue = 'Automatic'
}
