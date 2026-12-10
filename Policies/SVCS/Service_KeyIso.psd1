###############################################################################
# Service_KeyIso.psd1
# Aislamiento de claves CNG (KeyIso)
###############################################################################

@{
  Name          = 'Service_KeyIso'
  Description   = 'Aislamiento de claves CNG (KeyIso)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.10'
  ServiceName   = 'KeyIso'
  ExpectedValue = 'Automatic'
}
