###############################################################################
# Service_seclogon.psd1
# Inicio de sesión secundario (seclogon)
###############################################################################

@{
  Name          = 'Service_seclogon'
  Description   = 'Inicio de sesión secundario (seclogon)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'seclogon'
  ExpectedValue = 'Disabled'
}
