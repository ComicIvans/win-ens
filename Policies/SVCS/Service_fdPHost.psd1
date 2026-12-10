###############################################################################
# Service_fdPHost.psd1
# Host de proveedor de detección de función (fdPHost)
###############################################################################

@{
  Name          = 'Service_fdPHost'
  Description   = 'Host de proveedor de detección de función (fdPHost)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'fdPHost'
  ExpectedValue = 'Automatic'
}
