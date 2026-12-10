###############################################################################
# Crypto_ForceStrongKeyProtection.psd1
# Criptografía de sistema: forzar la protección con claves seguras para las
# claves de usuario almacenadas en el equipo
###############################################################################

@{
  Name             = 'Crypto_ForceStrongKeyProtection'
  Description      = 'Criptografía de sistema: forzar la protección con claves seguras para las claves de usuario almacenadas en el equipo'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.10'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\Cryptography'
  Property         = 'ForceKeyProtection'
  ExpectedValue    = 2
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(2)
}
