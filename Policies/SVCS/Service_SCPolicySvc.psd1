###############################################################################
# Service_SCPolicySvc.psd1
# Directiva de extracción de tarjetas inteligentes (SCPolicySvc)
###############################################################################

@{
  Name          = 'Service_SCPolicySvc'
  Description   = 'Directiva de extracción de tarjetas inteligentes (SCPolicySvc)'
  Type          = 'Service'
  EnsMeasure    = 'mp.eq.2'
  ServiceName   = 'SCPolicySvc'
  ExpectedValue = 'Automatic'
}
