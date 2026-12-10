###############################################################################
# Logon_BlockUserAccountDetails.psd1
# Inicio de sesión: no mostrar los detalles de la cuenta (por ejemplo, el
# correo) en la pantalla de inicio
###############################################################################

@{
  Name             = 'Logon_BlockUserAccountDetails'
  Description      = 'Inicio de sesión: no mostrar los detalles de la cuenta (por ejemplo, el correo) en la pantalla de inicio'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.6'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'
  Property         = 'BlockUserFromShowingAccountDetailsOnSignin'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.1.3'
  Source           = 'Guía'
}
