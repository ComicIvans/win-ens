###############################################################################
# Service_fhsvc.ps1
# Servicio de historial de archivos (fhsvc)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_fhsvc'
  Description   = 'Servicio de historial de archivos (fhsvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'fhsvc'
  ExpectedValue = 'Disabled'
}
