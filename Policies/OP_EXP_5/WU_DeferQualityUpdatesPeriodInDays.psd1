###############################################################################
# WU_DeferQualityUpdatesPeriodInDays.psd1
# Windows Update: días de aplazamiento de las actualizaciones de calidad
###############################################################################

@{
  Name             = 'WU_DeferQualityUpdatesPeriodInDays'
  Description      = 'Windows Update: días de aplazamiento de las actualizaciones de calidad'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.4'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\Windowsupdate'
  Property         = 'DeferQualityUpdatesPeriodInDays'
  ValueKind        = 'DWord'
  ExpectedValue    = 30
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(30)
  Reference        = 'CCN-STIC-599AB25 7.7.2'
  Source           = 'Guía'
}
