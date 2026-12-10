###############################################################################
# Biometrics_Enabled.psd1
# Biometría: permitir el uso de la biometría de Windows
###############################################################################

@{
  Name             = 'Biometrics_Enabled'
  Description      = 'Biometría: permitir el uso de la biometría de Windows'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.6'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\Biometrics'
  Property         = 'Enabled'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.1.3'
  Source           = 'Guía'
}
