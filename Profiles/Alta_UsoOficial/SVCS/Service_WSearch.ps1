###############################################################################
# Service_WSearch.ps1
# Windows Search (WSearch)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_WSearch'
  Description   = 'Windows Search (WSearch)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'WSearch'
  ExpectedValue = 'Disabled'
}
