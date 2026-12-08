###############################################################################
# Service_SmsRouter.ps1
# Servicio enrutador de SMS de Microsoft Windows. (SmsRouter)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_SmsRouter'
  Description   = 'Servicio enrutador de SMS de Microsoft Windows. (SmsRouter)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'SmsRouter'
  ExpectedValue = 'Disabled'
}
