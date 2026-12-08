###############################################################################
# Service_autotimesvc.ps1
# Hora de la red de telefonía móvil (autotimesvc)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_autotimesvc'
  Description   = 'Hora de la red de telefonía móvil (autotimesvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'autotimesvc'
  ExpectedValue = 'Disabled'
}
