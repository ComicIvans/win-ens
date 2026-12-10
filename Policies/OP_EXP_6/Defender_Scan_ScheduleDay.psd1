###############################################################################
# Defender_Scan_ScheduleDay.psd1
# Defender: día del análisis programado
###############################################################################

@{
  Name             = 'Defender_Scan_ScheduleDay'
  Description      = 'Defender: día del análisis programado'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Scan'
  Property         = 'ScheduleDay'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
