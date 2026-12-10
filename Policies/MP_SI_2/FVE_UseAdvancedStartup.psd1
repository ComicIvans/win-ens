###############################################################################
# FVE_UseAdvancedStartup.psd1
# BitLocker: requerir autenticación adicional al iniciar
###############################################################################

@{
  Name             = 'FVE_UseAdvancedStartup'
  Description      = 'BitLocker: requerir autenticación adicional al iniciar'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE'
  Property         = 'UseAdvancedStartup'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
