###############################################################################
# Defender_Scan_ScanParameters.psd1
# Defender: tipo de análisis programado
###############################################################################

@{
  Name             = 'Defender_Scan_ScanParameters'
  Description      = 'Defender: tipo de análisis programado'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Scan'
  Property         = 'ScanParameters'
  ValueKind        = 'DWord'
  ExpectedValue    = 2
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(2)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
