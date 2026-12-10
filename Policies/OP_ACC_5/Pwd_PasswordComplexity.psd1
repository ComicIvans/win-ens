###############################################################################
# Pwd_PasswordComplexity.psd1
# La contraseña debe cumplir los requisitos de complejidad
###############################################################################

@{
  Name             = 'Pwd_PasswordComplexity'
  Description      = 'La contraseña debe cumplir los requisitos de complejidad'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.6'
  Area             = 'System Access'
  Property         = 'PasswordComplexity'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
}
