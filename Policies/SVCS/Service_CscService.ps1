###############################################################################
# Service_CscService.ps1
# Archivos sin conexión (CscService)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_CscService'
  Description   = 'Archivos sin conexión (CscService)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'CscService'
  ExpectedValue = 'Disabled'
}
