###############################################################################
# Service_vmicvmsession.ps1
# Servicio PowerShell Direct de Hyper-V (vmicvmsession)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_vmicvmsession'
  Description   = 'Servicio PowerShell Direct de Hyper-V (vmicvmsession)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'vmicvmsession'
  ExpectedValue = 'Disabled'
  AccessRisk    = 'VirtualMachine'
}
