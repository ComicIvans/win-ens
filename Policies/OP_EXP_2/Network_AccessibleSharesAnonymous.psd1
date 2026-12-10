###############################################################################
# Network_AccessibleSharesAnonymous.psd1
# Acceso a redes: recursos compartidos accesibles anónimamente
###############################################################################

@{
  Name             = 'Network_AccessibleSharesAnonymous'
  Description      = 'Acceso a redes: recursos compartidos accesibles anónimamente'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.2'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters'
  Property         = 'NullSessionShares'
  ExpectedValue    = @()
  ValueKind        = 'MultiString'
  ComparisonMethod = 'ExactSet'
}
