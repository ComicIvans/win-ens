###############################################################################
# Accounts_AdminAccountStatus.psd1
# Cuentas: estado de la cuenta Administrador integrada
###############################################################################

@{
  Name             = 'Accounts_AdminAccountStatus'
  Description      = 'Cuentas: estado de la cuenta Administrador integrada'
  Type             = 'Security'
  EnsMeasure       = 'op.exp.2'
  Area             = 'System Access'
  Property         = 'EnableAdminAccount'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  SetNotice        = 'Se deshabilitará la cuenta Administrador integrada. Antes de aplicarlo, comprueba que existe otra cuenta de administrador habilitada con la que puedas iniciar sesión.'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
