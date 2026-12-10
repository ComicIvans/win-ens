###############################################################################
# Defender_Scan_QuickScanInterval.psd1
# Defender: intervalo en horas entre análisis rápidos
###############################################################################

@{
  Name             = 'Defender_Scan_QuickScanInterval'
  Description      = 'Defender: intervalo en horas entre análisis rápidos'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Scan'
  Property         = 'QuickScanInterval'
  ValueKind        = 'DWord'
  ExpectedValue    = 24
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(24)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
