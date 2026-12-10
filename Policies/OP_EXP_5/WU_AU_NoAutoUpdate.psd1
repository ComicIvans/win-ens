###############################################################################
# WU_AU_NoAutoUpdate.psd1
# Windows Update: mantener activadas las actualizaciones automáticas
###############################################################################

@{
  Name             = 'WU_AU_NoAutoUpdate'
  Description      = 'Windows Update: mantener activadas las actualizaciones automáticas'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.4'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\Windowsupdate\AU'
  Property         = 'NoAutoUpdate'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.7.2'
  Source           = 'Guía'
}
