###############################################################################
# DC_LDAPServerSigningRequirements.psd1
# Controlador de dominio: requisitos de firma de servidor LDAP
###############################################################################

@{
  Name             = 'DC_LDAPServerSigningRequirements'
  Description      = 'Controlador de dominio: requisitos de firma de servidor LDAP'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.3'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\NTDS\Parameters'
  Property         = 'LDAPServerIntegrity'
  ExpectedValue    = 2
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(2)
  AppliesTo        = 'DomainController'
}
