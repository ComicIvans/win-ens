###############################################################################
# Defender_Sig_AVSignatureDue.psd1
# Defender: días máximos de antigüedad de las firmas antivirus
###############################################################################

@{
  Name             = 'Defender_Sig_AVSignatureDue'
  Description      = 'Defender: días máximos de antigüedad de las firmas antivirus'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Signature Updates'
  Property         = 'AVSignatureDue'
  ValueKind        = 'DWord'
  ExpectedValue    = 7
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(7)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
