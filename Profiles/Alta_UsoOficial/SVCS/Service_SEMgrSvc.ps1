###############################################################################
# Service_SEMgrSvc.ps1
# Administrador de pagos y NFC/SE (SEMgrSvc)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_SEMgrSvc'
  Description   = 'Administrador de pagos y NFC/SE (SEMgrSvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'SEMgrSvc'
  ExpectedValue = 'Disabled'
}
