###############################################################################
# Service_SSDPSRV.psd1
# Detección SSDP (SSDPSRV)
###############################################################################

@{
  Name          = 'Service_SSDPSRV'
  Description   = 'Detección SSDP (SSDPSRV)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'SSDPSRV'
  ExpectedValue = 'Automatic'
}
