###############################################################################
# NetSec_RestrictNTLM_AuthInDomain.psd1
# Seguridad de red: restringir NTLM: autenticación NTLM en este dominio
###############################################################################

@{
  Name             = 'NetSec_RestrictNTLM_AuthInDomain'
  Description      = 'Seguridad de red: restringir NTLM: autenticación NTLM en este dominio'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.3'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\Netlogon\Parameters'
  Property         = 'RestrictNTLMInDomain'
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  ExpectedValue    = 1
  AllowedValues    = @(1, 3, 5, 7)
  AppliesTo        = 'DomainController'
}
