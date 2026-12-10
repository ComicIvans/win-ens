###############################################################################
# Defender_DisableRoutinelyTakingAction.psd1
# Defender: actuar automáticamente ante las amenazas detectadas
###############################################################################

@{
  Name             = 'Defender_DisableRoutinelyTakingAction'
  Description      = 'Defender: actuar automáticamente ante las amenazas detectadas'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender'
  Property         = 'DisableRoutinelyTakingAction'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
