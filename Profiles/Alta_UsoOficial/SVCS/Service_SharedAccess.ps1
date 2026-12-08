###############################################################################
# Service_SharedAccess.ps1
# Conexión compartida a Internet (ICS) (SharedAccess)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_SharedAccess'
  Description   = 'Conexión compartida a Internet (ICS) (SharedAccess)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'SharedAccess'
  ExpectedValue = 'Disabled'
}
