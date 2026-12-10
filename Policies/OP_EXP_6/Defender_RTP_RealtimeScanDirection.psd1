###############################################################################
# Defender_RTP_RealtimeScanDirection.psd1
# Defender: analizar archivos entrantes y salientes en tiempo real
###############################################################################

@{
  Name             = 'Defender_RTP_RealtimeScanDirection'
  Description      = 'Defender: analizar archivos entrantes y salientes en tiempo real'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Real-Time Protection'
  Property         = 'RealtimeScanDirection'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
