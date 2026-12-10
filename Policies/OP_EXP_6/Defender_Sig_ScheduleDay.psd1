###############################################################################
# Defender_Sig_ScheduleDay.psd1
# Defender: día de la comprobación programada de firmas
###############################################################################

@{
  Name             = 'Defender_Sig_ScheduleDay'
  Description      = 'Defender: día de la comprobación programada de firmas'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Signature Updates'
  Property         = 'ScheduleDay'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
