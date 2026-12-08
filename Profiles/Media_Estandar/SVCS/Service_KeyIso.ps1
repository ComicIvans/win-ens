###############################################################################
# Service_KeyIso.ps1
# Aislamiento de claves CNG (KeyIso)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_KeyIso'
  Description   = 'Aislamiento de claves CNG (KeyIso)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.10'
  ServiceName   = 'KeyIso'
  ExpectedValue = 'Automatic'
}
