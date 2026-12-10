###############################################################################
# Defender_RTP_LocalOverrideBehaviorMonitoring.psd1
# Defender: no permitir invalidar localmente la supervisión de comportamiento
###############################################################################

@{
  Name             = 'Defender_RTP_LocalOverrideBehaviorMonitoring'
  Description      = 'Defender: no permitir invalidar localmente la supervisión de comportamiento'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Real-Time Protection'
  Property         = 'LocalSettingOverrideDisableBehaviorMonitoring'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
