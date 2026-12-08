###############################################################################
# Service_XboxGipSvc.ps1
# Xbox Accessory Management Service (XboxGipSvc)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_XboxGipSvc'
  Description   = 'Xbox Accessory Management Service (XboxGipSvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'XboxGipSvc'
  ExpectedValue = 'Disabled'
}
