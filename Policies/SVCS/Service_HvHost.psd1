###############################################################################
# Service_HvHost.psd1
# Servicio de host HV (HvHost)
###############################################################################

@{
  Name          = 'Service_HvHost'
  Description   = 'Servicio de host HV (HvHost)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'HvHost'
  ExpectedValue = 'Disabled'
  AccessRisk    = 'VirtualMachine'
}
