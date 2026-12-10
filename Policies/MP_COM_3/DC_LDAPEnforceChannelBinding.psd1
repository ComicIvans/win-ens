###############################################################################
# DC_LDAPEnforceChannelBinding.psd1
# Controlador de dominio: exigir el enlace de canal (channel binding) en LDAP
###############################################################################

@{
  Name             = 'DC_LDAPEnforceChannelBinding'
  Description      = 'Controlador de dominio: exigir el enlace de canal (channel binding) en LDAP'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.3'
  Path             = 'HKLM:\System\CurrentControlSet\Services\NTDS\Parameters'
  Property         = 'LdapEnforceChannelBinding'
  ValueKind        = 'DWord'
  ExpectedValue    = 2
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(2)
  AppliesTo        = 'DomainController'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
