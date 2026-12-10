###############################################################################
# Defender_RTP_LocalOverrideIOAVProtection.psd1
# Defender: no permitir invalidar localmente el análisis de descargas y
# adjuntos
###############################################################################

@{
  Name             = 'Defender_RTP_LocalOverrideIOAVProtection'
  Description      = 'Defender: no permitir invalidar localmente el análisis de descargas y adjuntos'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Real-Time Protection'
  Property         = 'LocalSettingOverrideDisableIOAVProtection'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
