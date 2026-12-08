###############################################################################
# Service_DeviceAssociationService.ps1
# Servicio de asociación de dispositivos (DeviceAssociationService)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_DeviceAssociationService'
  Description   = 'Servicio de asociación de dispositivos (DeviceAssociationService)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'DeviceAssociationService'
  ExpectedValue = 'Manual'
}
