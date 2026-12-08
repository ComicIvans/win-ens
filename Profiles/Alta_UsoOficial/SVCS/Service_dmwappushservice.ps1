###############################################################################
# Service_dmwappushservice.ps1
# Servicio de enrutamiento de mensajes de inserción del Protocolo de aplicación inalámbrica (WAP) de administración de dispositivos (dmwappushservice)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_dmwappushservice'
  Description   = 'Servicio de enrutamiento de mensajes de inserción del Protocolo de aplicación inalámbrica (WAP) de administración de dispositivos (dmwappushservice)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'dmwappushservice'
  ExpectedValue = 'Disabled'
}
