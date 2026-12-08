###############################################################################
# Service_RetailDemo.ps1
# Servicio de prueba comercial (RetailDemo)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_RetailDemo'
  Description   = 'Servicio de prueba comercial (RetailDemo)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'RetailDemo'
  ExpectedValue = 'Disabled'
}
