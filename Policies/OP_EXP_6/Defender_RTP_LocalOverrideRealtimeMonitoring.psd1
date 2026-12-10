###############################################################################
# Defender_RTP_LocalOverrideRealtimeMonitoring.psd1
# Defender: no permitir invalidar localmente la protección en tiempo real
###############################################################################

@{
  Name             = 'Defender_RTP_LocalOverrideRealtimeMonitoring'
  Description      = 'Defender: no permitir invalidar localmente la protección en tiempo real'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Real-Time Protection'
  Property         = 'LocalSettingOverrideDisableRealtimeMonitoring'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
