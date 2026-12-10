###############################################################################
# Defender_Scan_ScheduleTime.psd1
# Defender: hora del análisis programado
###############################################################################

@{
  Name             = 'Defender_Scan_ScheduleTime'
  Description      = 'Defender: hora del análisis programado'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Scan'
  Property         = 'ScheduleTime'
  ValueKind        = 'DWord'
  ExpectedValue    = 120
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(120)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
