###############################################################################
# Biometrics_DomainAccounts.psd1
# Biometría: permitir que los usuarios del dominio inicien sesión con biometría
###############################################################################

@{
  Name             = 'Biometrics_DomainAccounts'
  Description      = 'Biometría: permitir que los usuarios del dominio inicien sesión con biometría'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.6'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\Biometrics\Credential Provider'
  Property         = 'Domain Accounts'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  AppliesTo        = 'DomainMember'
  Reference        = 'CCN-STIC-599AB25 7.1.3'
  Source           = 'Guía'
}
