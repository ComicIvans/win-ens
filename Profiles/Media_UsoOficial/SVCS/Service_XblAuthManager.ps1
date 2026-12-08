###############################################################################
# Service_XblAuthManager.ps1
# Administración de autenticación de Xbox Live (XblAuthManager)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_XblAuthManager'
  Description   = 'Administración de autenticación de Xbox Live (XblAuthManager)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'XblAuthManager'
  ExpectedValue = 'Disabled'
}
