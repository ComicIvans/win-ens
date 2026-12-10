###############################################################################
# Defender_NIS_DisableSignatureRetirement.psd1
# Defender: mantener la retirada de definiciones de la inspección de red
###############################################################################

@{
  Name             = 'Defender_NIS_DisableSignatureRetirement'
  Description      = 'Defender: mantener la retirada de definiciones de la inspección de red'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\NIS\Consumers\IPS'
  Property         = 'DisableSignatureRetirement'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
