###############################################################################
# Defender_Scan_CheckSignaturesBeforeScan.psd1
# Defender: actualizar las firmas antes de un análisis programado
###############################################################################

@{
  Name             = 'Defender_Scan_CheckSignaturesBeforeScan'
  Description      = 'Defender: actualizar las firmas antes de un análisis programado'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Scan'
  Property         = 'CheckForSignaturesBeforeRunningScan'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
