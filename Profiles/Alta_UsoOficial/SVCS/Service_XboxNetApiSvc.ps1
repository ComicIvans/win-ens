###############################################################################
# Service_XboxNetApiSvc.ps1
# Servicio de red de Xbox Live (XboxNetApiSvc)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_XboxNetApiSvc'
  Description   = 'Servicio de red de Xbox Live (XboxNetApiSvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'XboxNetApiSvc'
  ExpectedValue = 'Disabled'
}
