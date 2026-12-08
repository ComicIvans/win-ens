###############################################################################
# Service_TermService.ps1
# Servicios de Escritorio remoto (TermService)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_TermService'
  Description   = 'Servicios de Escritorio remoto (TermService)'
  Type          = 'Service'
  EnsMeasure    = 'op.acc.4'
  ServiceName   = 'TermService'
  ExpectedValue = 'Disabled'
  AccessRisk    = 'RemoteDesktop'
}
