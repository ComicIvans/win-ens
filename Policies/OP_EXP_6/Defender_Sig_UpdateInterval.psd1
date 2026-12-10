###############################################################################
# Defender_Sig_UpdateInterval.psd1
# Defender: intervalo en horas entre comprobaciones de firmas
###############################################################################

@{
  Name             = 'Defender_Sig_UpdateInterval'
  Description      = 'Defender: intervalo en horas entre comprobaciones de firmas'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Signature Updates'
  Property         = 'SignatureUpdateInterval'
  ValueKind        = 'DWord'
  ExpectedValue    = 24
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(24)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
