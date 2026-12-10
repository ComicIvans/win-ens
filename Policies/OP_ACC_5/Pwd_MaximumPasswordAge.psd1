###############################################################################
# Pwd_MaximumPasswordAge.psd1
# Vigencia máxima de la contraseña
###############################################################################

@{
  Name             = 'Pwd_MaximumPasswordAge'
  Description      = 'Vigencia máxima de la contraseña'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.6'
  Area             = 'System Access'
  Property         = 'MaximumPasswordAge'
  ExpectedValue    = 60
  ComparisonMethod = 'LessOrEqual'
  MinimumValue     = 1
}
