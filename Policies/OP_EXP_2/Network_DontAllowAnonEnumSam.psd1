###############################################################################
# Network_DontAllowAnonEnumSam.psd1
# Acceso a redes: no permitir enumeraciones anónimas de cuentas SAM
###############################################################################

@{
  Name             = 'Network_DontAllowAnonEnumSam'
  Description      = 'Acceso a redes: no permitir enumeraciones anónimas de cuentas SAM'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.2'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa'
  Property         = 'RestrictAnonymousSAM'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
}
