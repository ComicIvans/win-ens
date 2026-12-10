###############################################################################
# Defender_RTP_LocalOverrideOnAccessProtection.psd1
# Defender: no permitir invalidar localmente la supervisión de archivos y
# programas
###############################################################################

@{
  Name             = 'Defender_RTP_LocalOverrideOnAccessProtection'
  Description      = 'Defender: no permitir invalidar localmente la supervisión de archivos y programas'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Real-Time Protection'
  Property         = 'LocalSettingOverrideDisableOnAccessProtection'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
