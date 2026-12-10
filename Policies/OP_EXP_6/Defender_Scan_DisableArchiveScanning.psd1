###############################################################################
# Defender_Scan_DisableArchiveScanning.psd1
# Defender: analizar archivos comprimidos
###############################################################################

@{
  Name             = 'Defender_Scan_DisableArchiveScanning'
  Description      = 'Defender: analizar archivos comprimidos'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Scan'
  Property         = 'DisableArchiveScanning'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
