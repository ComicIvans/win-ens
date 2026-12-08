###############################################################################
# Service_icssvc.ps1
# Servicio de zona con cobertura inalámbrica móvil de Windows (icssvc)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_icssvc'
  Description   = 'Servicio de zona con cobertura inalámbrica móvil de Windows (icssvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'icssvc'
  ExpectedValue = 'Disabled'
}
