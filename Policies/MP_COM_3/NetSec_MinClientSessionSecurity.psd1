###############################################################################
# NetSec_MinClientSessionSecurity.psd1
# Seguridad de red: seguridad de sesión mínima para clientes NTLM basados en
# SSP (incluida RPC segura)
###############################################################################

@{
  Name             = 'NetSec_MinClientSessionSecurity'
  Description      = 'Seguridad de red: seguridad de sesión mínima para clientes NTLM basados en SSP (incluida RPC segura)'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.3'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa\MSV1_0'
  Property         = 'NtlmMinClientSec'
  ExpectedValue    = 537395200
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(537395200)
}
