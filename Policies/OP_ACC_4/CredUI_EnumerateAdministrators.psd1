###############################################################################
# CredUI_EnumerateAdministrators.psd1
# Interfaz de credenciales: no enumerar las cuentas de administrador al
# solicitar elevación
###############################################################################

@{
  Name             = 'CredUI_EnumerateAdministrators'
  Description      = 'Interfaz de credenciales: no enumerar las cuentas de administrador al solicitar elevación'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.4'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\CredUI'
  Property         = 'EnumerateAdministrators'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.1.3'
  Source           = 'Guía'
}
