###############################################################################
# Defender_Sig_DisableScanOnUpdate.psd1
# Defender: analizar tras actualizar las firmas
###############################################################################

@{
  Name             = 'Defender_Sig_DisableScanOnUpdate'
  Description      = 'Defender: analizar tras actualizar las firmas'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Signature Updates'
  Property         = 'DisableScanOnUpdate'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
