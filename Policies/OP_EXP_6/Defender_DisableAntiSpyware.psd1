###############################################################################
# Defender_DisableAntiSpyware.psd1
# Defender: no desactivar el antivirus de Microsoft Defender
###############################################################################

@{
  Name             = 'Defender_DisableAntiSpyware'
  Description      = 'Defender: no desactivar el antivirus de Microsoft Defender'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender'
  Property         = 'DisableAntiSpyware'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
