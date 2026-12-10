###############################################################################
# Defender_RandomizeScheduleTaskTimes.psd1
# Defender: no aleatorizar la hora de las tareas programadas
###############################################################################

@{
  Name             = 'Defender_RandomizeScheduleTaskTimes'
  Description      = 'Defender: no aleatorizar la hora de las tareas programadas'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender'
  Property         = 'RandomizeScheduleTaskTimes'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
