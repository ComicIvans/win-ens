###############################################################################
# Service_vmickvpexchange.psd1
# Servicio de intercambio de datos de Hyper-V (vmickvpexchange)
###############################################################################

@{
  Name          = 'Service_vmickvpexchange'
  Description   = 'Servicio de intercambio de datos de Hyper-V (vmickvpexchange)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'vmickvpexchange'
  ExpectedValue = 'Disabled'
  AccessRisk    = 'VirtualMachine'
}
