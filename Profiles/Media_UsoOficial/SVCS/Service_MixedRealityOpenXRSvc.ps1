###############################################################################
# Service_MixedRealityOpenXRSvc.ps1
# Servicio OpenXR de Windows Mixed Reality (MixedRealityOpenXRSvc)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_MixedRealityOpenXRSvc'
  Description   = 'Servicio OpenXR de Windows Mixed Reality (MixedRealityOpenXRSvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'MixedRealityOpenXRSvc'
  ExpectedValue = 'Disabled'
}
