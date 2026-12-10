###############################################################################
# Defender_NIS_DisableProtocolRecognition.psd1
# Defender: mantener el reconocimiento de protocolos (inspección de red)
###############################################################################

@{
  Name             = 'Defender_NIS_DisableProtocolRecognition'
  Description      = 'Defender: mantener el reconocimiento de protocolos (inspección de red)'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\NIS'
  Property         = 'DisableProtocolRecognition'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
