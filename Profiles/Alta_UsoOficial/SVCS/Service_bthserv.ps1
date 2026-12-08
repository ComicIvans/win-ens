###############################################################################
# Service_bthserv.ps1
# Servicio de compatibilidad con Bluetooth (bthserv)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_bthserv'
  Description   = 'Servicio de compatibilidad con Bluetooth (bthserv)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'bthserv'
  ExpectedValue = 'Automatic'
}
