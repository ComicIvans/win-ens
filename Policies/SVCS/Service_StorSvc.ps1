###############################################################################
# Service_StorSvc.ps1
# Servicio de almacenamiento (StorSvc)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_StorSvc'
  Description   = 'Servicio de almacenamiento (StorSvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'StorSvc'
  ExpectedValue = 'Automatic'
}
