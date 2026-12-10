###############################################################################
# Biometrics_EnhancedAntiSpoofing.psd1
# Biometría: exigir la protección mejorada contra suplantación del
# reconocimiento facial
###############################################################################

@{
  Name             = 'Biometrics_EnhancedAntiSpoofing'
  Description      = 'Biometría: exigir la protección mejorada contra suplantación del reconocimiento facial'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.6'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\Biometrics\FacialFeatures'
  Property         = 'EnhancedAntiSpoofing'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.1.3'
  Source           = 'Guía'
}
