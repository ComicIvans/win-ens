###############################################################################
# Pwd_RequireLogonToChangePassword.psd1
# Exigir inicio de sesión para cambiar la contraseña (deshabilitado)
###############################################################################

@{
  Name             = 'Pwd_RequireLogonToChangePassword'
  Description      = 'Exigir inicio de sesión para cambiar la contraseña (deshabilitado)'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.6'
  Area             = 'System Access'
  Property         = 'RequireLogonToChangePassword'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.3.3'
  Source           = 'Guía'
}
