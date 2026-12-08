###############################################################################
# Service_vmicvss.ps1
# Solicitante de instantáneas de volumen de Hyper-V (vmicvss)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_vmicvss'
  Description   = 'Solicitante de instantáneas de volumen de Hyper-V (vmicvss)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'vmicvss'
  ExpectedValue = 'Disabled'
  AccessRisk    = 'VirtualMachine'
}
