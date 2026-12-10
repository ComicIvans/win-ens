###############################################################################
# WU_SetDisableUXWUAccess.psd1
# Windows Update: no impedir a los usuarios el acceso a las funciones de
# Windows Update
###############################################################################

@{
  Name             = 'WU_SetDisableUXWUAccess'
  Description      = 'Windows Update: no impedir a los usuarios el acceso a las funciones de Windows Update'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.4'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\Windowsupdate'
  Property         = 'SetDisableUXWUAccess'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.7.2'
  Source           = 'Guía'
}
