###############################################################################
# Service_camsvc.ps1
# Servicio Administrador de funcionalidad de acceso (camsvc)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_camsvc'
  Description   = 'Servicio Administrador de funcionalidad de acceso (camsvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'camsvc'
  ExpectedValue = 'Manual'
}
