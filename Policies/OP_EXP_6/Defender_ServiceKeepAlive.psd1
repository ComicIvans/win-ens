###############################################################################
# Defender_ServiceKeepAlive.psd1
# Defender: mantener el servicio antimalware siempre en ejecución
###############################################################################

@{
  Name             = 'Defender_ServiceKeepAlive'
  Description      = 'Defender: mantener el servicio antimalware siempre en ejecución'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender'
  Property         = 'ServiceKeepAlive'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
