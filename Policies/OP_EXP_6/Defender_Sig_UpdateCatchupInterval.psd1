###############################################################################
# Defender_Sig_UpdateCatchupInterval.psd1
# Defender: días sin actualizar las firmas antes de forzar la actualización
###############################################################################

@{
  Name             = 'Defender_Sig_UpdateCatchupInterval'
  Description      = 'Defender: días sin actualizar las firmas antes de forzar la actualización'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Signature Updates'
  Property         = 'SignatureUpdateCatchupInterval'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
