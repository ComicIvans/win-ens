###############################################################################
# Logon_DontEnumerateConnectedUsers.psd1
# Inicio de sesión: no enumerar los usuarios conectados en un equipo unido a un
# dominio
###############################################################################

@{
  Name             = 'Logon_DontEnumerateConnectedUsers'
  Description      = 'Inicio de sesión: no enumerar los usuarios conectados en un equipo unido a un dominio'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.6'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'
  Property         = 'DontEnumerateConnectedUsers'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  AppliesTo        = 'DomainMember'
  Reference        = 'CCN-STIC-599AB25 7.1.3'
  Source           = 'Guía'
}
