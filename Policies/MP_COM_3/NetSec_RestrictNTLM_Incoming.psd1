###############################################################################
# NetSec_RestrictNTLM_Incoming.psd1
# Seguridad de red: restringir NTLM: tráfico NTLM entrante
###############################################################################

@{
  Name             = 'NetSec_RestrictNTLM_Incoming'
  Description      = 'Seguridad de red: restringir NTLM: tráfico NTLM entrante'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.3'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa\MSV1_0'
  Property         = 'RestrictReceivingNTLMTraffic'
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  ExpectedValue    = 1
  AllowedValues    = @(1, 2)
}
