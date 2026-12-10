###############################################################################
# Defender_Scan_MappedNetworkDrives.psd1
# Defender: incluir las unidades de red asignadas en el análisis completo
###############################################################################

@{
  Name             = 'Defender_Scan_MappedNetworkDrives'
  Description      = 'Defender: incluir las unidades de red asignadas en el análisis completo'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Scan'
  Property         = 'DisableScanningMappedNetworkDrivesForFullScan'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
