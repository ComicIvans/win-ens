###############################################################################
# Defender_DisableAutoExclusions.psd1
# Defender: desactivar las exclusiones automáticas
###############################################################################

@{
  Name             = 'Defender_DisableAutoExclusions'
  Description      = 'Defender: desactivar las exclusiones automáticas'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Exclusions'
  Property         = 'DisableAutoExclusions'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
