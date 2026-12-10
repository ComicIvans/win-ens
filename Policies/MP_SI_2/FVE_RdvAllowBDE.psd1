###############################################################################
# FVE_RdvAllowBDE.psd1
# BitLocker: permitir que los usuarios cifren las unidades extraíbles
###############################################################################

@{
  Name             = 'FVE_RdvAllowBDE'
  Description      = 'BitLocker: permitir que los usuarios cifren las unidades extraíbles'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE'
  Property         = 'RDVAllowBDE'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
