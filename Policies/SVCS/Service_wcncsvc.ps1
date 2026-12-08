###############################################################################
# Service_wcncsvc.ps1
# Registrador de configuración de Windows Connect Now (wcncsvc)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_wcncsvc'
  Description   = 'Registrador de configuración de Windows Connect Now (wcncsvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'wcncsvc'
  ExpectedValue = 'Disabled'
}
