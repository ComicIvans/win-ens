###############################################################################
# Service_PhoneSvc.ps1
# Servicio telefónico (PhoneSvc)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_PhoneSvc'
  Description   = 'Servicio telefónico (PhoneSvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'PhoneSvc'
  ExpectedValue = 'Disabled'
}
