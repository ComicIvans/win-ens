###############################################################################
# WU_DeferFeatureUpdatesPeriodInDays.psd1
# Windows Update: días de aplazamiento de las actualizaciones de
# características
###############################################################################

@{
  Name             = 'WU_DeferFeatureUpdatesPeriodInDays'
  Description      = 'Windows Update: días de aplazamiento de las actualizaciones de características'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.4'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\Windowsupdate'
  Property         = 'DeferFeatureUpdatesPeriodInDays'
  ValueKind        = 'DWord'
  ExpectedValue    = 365
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(365)
  Reference        = 'CCN-STIC-599AB25 7.7.2'
  Source           = 'Guía'
}
