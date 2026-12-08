###############################################################################
# Service_RmSvc.ps1
# Servicio de administración de radio (RmSvc)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_RmSvc'
  Description   = 'Servicio de administración de radio (RmSvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'RmSvc'
  ExpectedValue = 'Disabled'
}
