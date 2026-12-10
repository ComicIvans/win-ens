###############################################################################
# Service_diagsvc.psd1
# Diagnostic Execution Service (diagsvc)
###############################################################################

@{
  Name          = 'Service_diagsvc'
  Description   = 'Diagnostic Execution Service (diagsvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'diagsvc'
  ExpectedValue = 'Disabled'
}
