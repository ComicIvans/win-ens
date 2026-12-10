###############################################################################
# Defender_RTP_DisableIOAVProtection.psd1
# Defender: analizar los archivos descargados y adjuntos
###############################################################################

@{
  Name             = 'Defender_RTP_DisableIOAVProtection'
  Description      = 'Defender: analizar los archivos descargados y adjuntos'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Real-Time Protection'
  Property         = 'DisableIOAVProtection'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
