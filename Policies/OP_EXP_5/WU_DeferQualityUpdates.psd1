###############################################################################
# WU_DeferQualityUpdates.psd1
# Windows Update: aplazar las actualizaciones de calidad
###############################################################################

@{
  Name             = 'WU_DeferQualityUpdates'
  Description      = 'Windows Update: aplazar las actualizaciones de calidad'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.4'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\Windowsupdate'
  Property         = 'DeferQualityUpdates'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.7.2'
  Source           = 'Guía'
}
