###############################################################################
# Service_vmicheartbeat.ps1
# Servicio de latido de Hyper-V (vmicheartbeat)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_vmicheartbeat'
  Description   = 'Servicio de latido de Hyper-V (vmicheartbeat)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'vmicheartbeat'
  ExpectedValue = 'Disabled'
  AccessRisk    = 'VirtualMachine'
}
