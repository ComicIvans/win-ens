###############################################################################
# Pwd_MinimumPasswordAge.psd1
# Vigencia mínima de la contraseña
###############################################################################

@{
  Name             = 'Pwd_MinimumPasswordAge'
  Description      = 'Vigencia mínima de la contraseña'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.6'
  Area             = 'System Access'
  Property         = 'MinimumPasswordAge'
  ExpectedValue    = 2
  ComparisonMethod = 'GreaterOrEqual'
}
