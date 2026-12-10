###############################################################################
# WU_AU_IncludeRecommendedUpdates.psd1
# Windows Update: incluir las actualizaciones recomendadas en las automáticas
###############################################################################

@{
  Name             = 'WU_AU_IncludeRecommendedUpdates'
  Description      = 'Windows Update: incluir las actualizaciones recomendadas en las automáticas'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.4'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\Windowsupdate\AU'
  Property         = 'IncludeRecommendedUpdates'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.7.2'
  Source           = 'Guía'
}
