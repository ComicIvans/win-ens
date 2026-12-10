###############################################################################
# Defender_Sig_ASSignatureDue.psd1
# Defender: días máximos de antigüedad de las firmas antispyware
###############################################################################

@{
  Name             = 'Defender_Sig_ASSignatureDue'
  Description      = 'Defender: días máximos de antigüedad de las firmas antispyware'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Signature Updates'
  Property         = 'ASSignatureDue'
  ValueKind        = 'DWord'
  ExpectedValue    = 7
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(7)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
