###############################################################################
# Defender_Scan_DisableRemovableDriveScanning.psd1
# Defender: analizar las unidades extraíbles en el análisis completo
###############################################################################

@{
  Name             = 'Defender_Scan_DisableRemovableDriveScanning'
  Description      = 'Defender: analizar las unidades extraíbles en el análisis completo'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Scan'
  Property         = 'DisableRemovableDriveScanning'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
