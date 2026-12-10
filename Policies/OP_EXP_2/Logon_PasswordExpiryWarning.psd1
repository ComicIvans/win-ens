###############################################################################
# Logon_PasswordExpiryWarning.psd1
# Inicio de sesión interactivo: pedir al usuario que cambie la contraseña
# antes de que expire
###############################################################################

@{
  Name             = 'Logon_PasswordExpiryWarning'
  Description      = 'Inicio de sesión interactivo: pedir al usuario que cambie la contraseña antes de que expire'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.6'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
  Property         = 'PasswordExpiryWarning'
  ExpectedValue    = 10
  ValueKind        = 'DWord'
  ComparisonMethod = 'LessOrEqual'
  MinimumValue     = 1
}
