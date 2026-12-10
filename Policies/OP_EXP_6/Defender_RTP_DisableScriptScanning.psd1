###############################################################################
# Defender_RTP_DisableScriptScanning.psd1
# Defender: analizar scripts
###############################################################################

@{
  Name             = 'Defender_RTP_DisableScriptScanning'
  Description      = 'Defender: analizar scripts'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Real-Time Protection'
  Property         = 'DisableScriptScanning'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
