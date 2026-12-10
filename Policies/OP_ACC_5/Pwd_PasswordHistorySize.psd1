###############################################################################
# Pwd_PasswordHistorySize.psd1
# Exigir historial de contraseñas
###############################################################################

@{
  Name             = 'Pwd_PasswordHistorySize'
  Description      = 'Exigir historial de contraseñas'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.6'
  Area             = 'System Access'
  Property         = 'PasswordHistorySize'
  ExpectedValue    = 24
  ComparisonMethod = 'GreaterOrEqual'
}
