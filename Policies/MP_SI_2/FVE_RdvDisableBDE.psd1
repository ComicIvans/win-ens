###############################################################################
# FVE_RdvDisableBDE.psd1
# BitLocker: permitir que los usuarios suspendan o descifren las unidades
# extraíbles
###############################################################################

@{
  Name             = 'FVE_RdvDisableBDE'
  Description      = 'BitLocker: permitir que los usuarios suspendan o descifren las unidades extraíbles'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE'
  Property         = 'RDVDisableBDE'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
