###############################################################################
# Service_SessionEnv.ps1
# Configuración de Escritorio remoto (SessionEnv)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_SessionEnv'
  Description   = 'Configuración de Escritorio remoto (SessionEnv)'
  Type          = 'Service'
  EnsMeasure    = 'op.acc.4'
  ServiceName   = 'SessionEnv'
  ExpectedValue = 'Disabled'
  AccessRisk    = 'RemoteDesktop'
}
