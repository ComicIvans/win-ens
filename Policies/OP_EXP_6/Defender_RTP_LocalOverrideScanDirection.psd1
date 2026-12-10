###############################################################################
# Defender_RTP_LocalOverrideScanDirection.psd1
# Defender: no permitir invalidar localmente la dirección del análisis en
# tiempo real
###############################################################################

@{
  Name             = 'Defender_RTP_LocalOverrideScanDirection'
  Description      = 'Defender: no permitir invalidar localmente la dirección del análisis en tiempo real'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Real-Time Protection'
  Property         = 'LocalSettingOverrideRealtimeScanDirection'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
