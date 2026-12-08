###############################################################################
# Service_vmicguestinterface.ps1
# Interfaz de servicio invitado de Hyper-V (vmicguestinterface)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_vmicguestinterface'
  Description   = 'Interfaz de servicio invitado de Hyper-V (vmicguestinterface)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'vmicguestinterface'
  ExpectedValue = 'Disabled'
  AccessRisk    = 'VirtualMachine'
}
