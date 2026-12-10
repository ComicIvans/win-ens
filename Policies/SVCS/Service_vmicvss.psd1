###############################################################################
# Service_vmicvss.psd1
# Solicitante de instantáneas de volumen de Hyper-V (vmicvss)
###############################################################################

@{
  Name          = 'Service_vmicvss'
  Description   = 'Solicitante de instantáneas de volumen de Hyper-V (vmicvss)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'vmicvss'
  ExpectedValue = 'Disabled'
  AccessRisk    = 'VirtualMachine'
}
