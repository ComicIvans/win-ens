###############################################################################
# Defender_RTP_DisableRawWriteNotification.psd1
# Defender: mantener las notificaciones de escritura directa en disco
###############################################################################

@{
  Name             = 'Defender_RTP_DisableRawWriteNotification'
  Description      = 'Defender: mantener las notificaciones de escritura directa en disco'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Real-Time Protection'
  Property         = 'DisableRawWriteNotification'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
