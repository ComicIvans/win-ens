###############################################################################
# Service_vmicheartbeat.psd1
# Servicio de latido de Hyper-V (vmicheartbeat)
###############################################################################

@{
  Name          = 'Service_vmicheartbeat'
  Description   = 'Servicio de latido de Hyper-V (vmicheartbeat)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'vmicheartbeat'
  ExpectedValue = 'Disabled'
  AccessRisk    = 'VirtualMachine'
}
