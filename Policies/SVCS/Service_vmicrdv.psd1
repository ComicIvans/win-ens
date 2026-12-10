###############################################################################
# Service_vmicrdv.psd1
# Servicio de virtualización de Escritorio remoto de Hyper-V (vmicrdv)
###############################################################################

@{
  Name          = 'Service_vmicrdv'
  Description   = 'Servicio de virtualización de Escritorio remoto de Hyper-V (vmicrdv)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'vmicrdv'
  ExpectedValue = 'Disabled'
  AccessRisk    = 'VirtualMachine'
}
