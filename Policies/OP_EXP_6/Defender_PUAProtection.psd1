###############################################################################
# Defender_PUAProtection.psd1
# Defender: bloquear aplicaciones potencialmente no deseadas
###############################################################################

@{
  Name             = 'Defender_PUAProtection'
  Description      = 'Defender: bloquear aplicaciones potencialmente no deseadas'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender'
  Property         = 'PUAProtection'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
