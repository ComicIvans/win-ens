###############################################################################
# NetSec_LDAPClientSigning.psd1
# Seguridad de red: requisitos de firma de cliente LDAP
###############################################################################

@{
  Name             = 'NetSec_LDAPClientSigning'
  Description      = 'Seguridad de red: requisitos de firma de cliente LDAP'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.3'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\LDAP'
  Property         = 'LDAPClientIntegrity'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1, 2)
}
