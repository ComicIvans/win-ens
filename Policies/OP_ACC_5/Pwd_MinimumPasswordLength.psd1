###############################################################################
# Pwd_MinimumPasswordLength.psd1
# Longitud mínima de la contraseña
###############################################################################

@{
  Name             = 'Pwd_MinimumPasswordLength'
  Description      = 'Longitud mínima de la contraseña'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.6'
  Area             = 'System Access'
  Property         = 'MinimumPasswordLength'
  ExpectedValue    = 10
  ComparisonMethod = 'GreaterOrEqual'
}
