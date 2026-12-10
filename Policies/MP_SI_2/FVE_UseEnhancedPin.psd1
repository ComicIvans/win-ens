###############################################################################
# FVE_UseEnhancedPin.psd1
# BitLocker: permitir PIN mejorados (letras y símbolos) en el inicio
###############################################################################

@{
  Name             = 'FVE_UseEnhancedPin'
  Description      = 'BitLocker: permitir PIN mejorados (letras y símbolos) en el inicio'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE'
  Property         = 'UseEnhancedPin'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
