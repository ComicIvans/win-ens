###############################################################################
# Service_vmicrdv.ps1
# Servicio de virtualización de Escritorio remoto de Hyper-V (vmicrdv)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_vmicrdv'
  Description   = 'Servicio de virtualización de Escritorio remoto de Hyper-V (vmicrdv)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'vmicrdv'
  ExpectedValue = 'Disabled'
  AccessRisk    = 'VirtualMachine'
}
