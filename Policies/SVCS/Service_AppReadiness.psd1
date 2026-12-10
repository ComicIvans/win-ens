###############################################################################
# Service_AppReadiness.psd1
# Preparación de aplicaciones (AppReadiness)
###############################################################################

@{
  Name          = 'Service_AppReadiness'
  Description   = 'Preparación de aplicaciones (AppReadiness)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.4'
  ServiceName   = 'AppReadiness'
  ExpectedValue = 'Manual'
  Reference     = 'CCN-STIC-599AB25 7.7.2'
  Source        = 'Guía'
}
