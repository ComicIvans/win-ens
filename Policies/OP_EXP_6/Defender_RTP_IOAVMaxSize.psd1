###############################################################################
# Defender_RTP_IOAVMaxSize.psd1
# Defender: tamaño máximo de descargas y adjuntos analizados
###############################################################################

@{
  Name             = 'Defender_RTP_IOAVMaxSize'
  Description      = 'Defender: tamaño máximo de descargas y adjuntos analizados'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Real-Time Protection'
  Property         = 'IOAVMaxSize'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
