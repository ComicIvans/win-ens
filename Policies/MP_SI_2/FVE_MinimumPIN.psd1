###############################################################################
# FVE_MinimumPIN.psd1
# BitLocker: longitud mínima del PIN de inicio
###############################################################################

@{
  Name             = 'FVE_MinimumPIN'
  Description      = 'BitLocker: longitud mínima del PIN de inicio'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE'
  Property         = 'MinimumPIN'
  ValueKind        = 'DWord'
  ExpectedValue    = 8
  ComparisonMethod = 'GreaterOrEqual'
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
