###############################################################################
# NetSec_RestrictNTLM_Outgoing.psd1
# Seguridad de red: restringir NTLM: tráfico NTLM saliente hacia servidores
# remotos (auditar)
###############################################################################

@{
  Name             = 'NetSec_RestrictNTLM_Outgoing'
  Description      = 'Seguridad de red: restringir NTLM: tráfico NTLM saliente hacia servidores remotos (auditar)'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.3'
  Path             = 'HKLM:\System\CurrentControlSet\Control\Lsa\MSV1_0'
  Property         = 'RestrictSendingNTLMTraffic'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
