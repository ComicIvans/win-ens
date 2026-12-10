###############################################################################
# Defender_NIS_DisableDatagramProcessing.psd1
# Defender: procesamiento de datagramas UDP en la inspección de red
###############################################################################

@{
  Name             = 'Defender_NIS_DisableDatagramProcessing'
  Description      = 'Defender: procesamiento de datagramas UDP en la inspección de red'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\NIS'
  Property         = 'DisableDatagramProcessing'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
