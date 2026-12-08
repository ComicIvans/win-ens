###############################################################################
# Service_SCPolicySvc.ps1
# Directiva de extracción de tarjetas inteligentes (SCPolicySvc)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_SCPolicySvc'
  Description   = 'Directiva de extracción de tarjetas inteligentes (SCPolicySvc)'
  Type          = 'Service'
  EnsMeasure    = 'mp.eq.2'
  ServiceName   = 'SCPolicySvc'
  ExpectedValue = 'Automatic'
}
