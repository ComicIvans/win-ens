###############################################################################
# Service_BTAGService.ps1
# Servicio de puerta de enlace de audio de Bluetooth (BTAGService)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_BTAGService'
  Description   = 'Servicio de puerta de enlace de audio de Bluetooth (BTAGService)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'BTAGService'
  ExpectedValue = 'Automatic'
}
