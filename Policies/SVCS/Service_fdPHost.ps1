###############################################################################
# Service_fdPHost.ps1
# Host de proveedor de detección de función (fdPHost)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_fdPHost'
  Description   = 'Host de proveedor de detección de función (fdPHost)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'fdPHost'
  ExpectedValue = 'Automatic'
}
