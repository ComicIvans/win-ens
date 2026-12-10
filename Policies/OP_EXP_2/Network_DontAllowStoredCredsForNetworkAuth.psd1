###############################################################################
# Network_DontAllowStoredCredsForNetworkAuth.psd1
# Acceso a redes: no permitir el almacenamiento de contraseñas y credenciales
# para la autenticación de la red
###############################################################################

@{
  Name             = 'Network_DontAllowStoredCredsForNetworkAuth'
  Description      = 'Acceso a redes: no permitir el almacenamiento de contraseñas y credenciales para la autenticación de la red'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.6'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa'
  Property         = 'DisableDomainCreds'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
}
