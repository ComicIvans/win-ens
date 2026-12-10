###############################################################################
# Service_vmicvmsession.psd1
# Servicio PowerShell Direct de Hyper-V (vmicvmsession)
###############################################################################

@{
  Name          = 'Service_vmicvmsession'
  Description   = 'Servicio PowerShell Direct de Hyper-V (vmicvmsession)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'vmicvmsession'
  ExpectedValue = 'Disabled'
  AccessRisk    = 'VirtualMachine'
}
