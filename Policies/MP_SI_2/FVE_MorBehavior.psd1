###############################################################################
# FVE_MorBehavior.psd1
# BitLocker: no impedir que se sobrescriba la memoria al reiniciar
###############################################################################

@{
  Name             = 'FVE_MorBehavior'
  Description      = 'BitLocker: no impedir que se sobrescriba la memoria al reiniciar'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE'
  Property         = 'MorBehavior'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
