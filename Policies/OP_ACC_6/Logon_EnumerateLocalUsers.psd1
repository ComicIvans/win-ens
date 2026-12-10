###############################################################################
# Logon_EnumerateLocalUsers.psd1
# Inicio de sesión: no enumerar los usuarios locales en equipos unidos a un
# dominio
###############################################################################

@{
  Name             = 'Logon_EnumerateLocalUsers'
  Description      = 'Inicio de sesión: no enumerar los usuarios locales en equipos unidos a un dominio'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.6'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'
  Property         = 'EnumerateLocalUsers'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  AppliesTo        = 'DomainMember'
  Reference        = 'CCN-STIC-599AB25 7.1.3'
  Source           = 'Guía'
}
