###############################################################################
# Network_SharingSecurityModel.psd1
# Acceso a redes: modelo de seguridad y uso compartido para cuentas locales
###############################################################################

@{
  Name             = 'Network_SharingSecurityModel'
  Description      = 'Acceso a redes: modelo de seguridad y uso compartido para cuentas locales'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.2'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa'
  Property         = 'ForceGuest'
  ExpectedValue    = 0
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
}
