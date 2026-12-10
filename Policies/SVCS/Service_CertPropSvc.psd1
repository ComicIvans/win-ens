###############################################################################
# Service_CertPropSvc.psd1
# Propagación de certificados (CertPropSvc)
###############################################################################

@{
  Name          = 'Service_CertPropSvc'
  Description   = 'Propagación de certificados (CertPropSvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.acc.6'
  ServiceName   = 'CertPropSvc'
  ExpectedValue = 'Automatic'
}
