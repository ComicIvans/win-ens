###############################################################################
# Accounts_GuestAccountStatus.psd1
# Cuentas: estado de la cuenta de invitado
###############################################################################

@{
  Name             = 'Accounts_GuestAccountStatus'
  Description      = 'Cuentas: estado de la cuenta de invitado'
  Type             = 'Security'
  EnsMeasure       = 'op.exp.2'
  Area             = 'System Access'
  Property         = 'EnableGuestAccount'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
}
