###############################################################################
# Pwd_ReversibleEncryption.psd1
# Almacenar contraseñas con cifrado reversible
###############################################################################

@{
  Name             = 'Pwd_ReversibleEncryption'
  Description      = 'Almacenar contraseñas con cifrado reversible'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.6'
  Area             = 'System Access'
  Property         = 'ClearTextPassword'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
}
