###############################################################################
# WU_DeferFeatureUpdates.psd1
# Windows Update: aplazar las actualizaciones de características
###############################################################################

@{
  Name             = 'WU_DeferFeatureUpdates'
  Description      = 'Windows Update: aplazar las actualizaciones de características'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.4'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\Windowsupdate'
  Property         = 'DeferFeatureUpdates'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.7.2'
  Source           = 'Guía'
}
