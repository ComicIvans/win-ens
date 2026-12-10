###############################################################################
# Defender_Scan_ScheduleQuickScanTime.psd1
# Defender: hora del análisis rápido diario
###############################################################################

@{
  Name             = 'Defender_Scan_ScheduleQuickScanTime'
  Description      = 'Defender: hora del análisis rápido diario'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Scan'
  Property         = 'ScheduleQuickScanTime'
  ValueKind        = 'DWord'
  ExpectedValue    = 60
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(60)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
