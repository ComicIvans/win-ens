###############################################################################
# Service_NlaSvc.ps1
# Reconocimiento de ubicación de red (NlaSvc)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_NlaSvc'
  Description   = 'Reconocimiento de ubicación de red (NlaSvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'NlaSvc'
  ExpectedValue = 'Automatic'
}
