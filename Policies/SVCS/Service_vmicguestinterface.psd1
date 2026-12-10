###############################################################################
# Service_vmicguestinterface.psd1
# Interfaz de servicio invitado de Hyper-V (vmicguestinterface)
###############################################################################

@{
  Name          = 'Service_vmicguestinterface'
  Description   = 'Interfaz de servicio invitado de Hyper-V (vmicguestinterface)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'vmicguestinterface'
  ExpectedValue = 'Disabled'
  AccessRisk    = 'VirtualMachine'
}
