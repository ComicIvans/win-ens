###############################################################################
# DC_NetlogonVulnerableChannelAllowList.psd1
# Controlador de dominio: ninguna cuenta queda exceptuada del canal seguro de
# Netlogon protegido (lista de excepciones vacía)
###############################################################################

@{
  Name             = 'DC_NetlogonVulnerableChannelAllowList'
  Description      = 'Controlador de dominio: ninguna cuenta queda exceptuada del canal seguro de Netlogon protegido (lista de excepciones vacía)'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.3'
  Path             = 'HKLM:\System\CurrentControlSet\Services\Netlogon\Parameters'
  Property         = 'VulnerableChannelAllowList'
  ValueKind        = 'String'
  ExpectedValue    = ''
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @('')
  AppliesTo        = 'DomainController'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
