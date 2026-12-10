###############################################################################
# Defender_NetworkProtection.psd1
# Defender: protección de red en modo bloqueo
###############################################################################

@{
  Name             = 'Defender_NetworkProtection'
  Description      = 'Defender: protección de red en modo bloqueo'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Windows Defender Exploit Guard\Network Protection'
  Property         = 'EnableNetworkProtection'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
