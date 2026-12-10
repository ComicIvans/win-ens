###############################################################################
# Service_vmicshutdown.psd1
# Servicio de cierre de invitado de Hyper-V (vmicshutdown)
###############################################################################

@{
  Name          = 'Service_vmicshutdown'
  Description   = 'Servicio de cierre de invitado de Hyper-V (vmicshutdown)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'vmicshutdown'
  ExpectedValue = 'Disabled'
  AccessRisk    = 'VirtualMachine'
}
