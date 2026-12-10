###############################################################################
# Defender_RTP_DisableRealtimeMonitoring.psd1
# Defender: mantener activa la protección en tiempo real
###############################################################################

@{
  Name             = 'Defender_RTP_DisableRealtimeMonitoring'
  Description      = 'Defender: mantener activa la protección en tiempo real'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Real-Time Protection'
  Property         = 'DisableRealtimeMonitoring'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
