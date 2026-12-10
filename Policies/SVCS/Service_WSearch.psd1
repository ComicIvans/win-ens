###############################################################################
# Service_WSearch.psd1
# Windows Search (WSearch)
###############################################################################

@{
  Name          = 'Service_WSearch'
  Description   = 'Windows Search (WSearch)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'WSearch'
  ExpectedValue = 'Disabled'
}
