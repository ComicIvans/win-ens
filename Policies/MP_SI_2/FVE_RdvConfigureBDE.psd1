###############################################################################
# FVE_RdvConfigureBDE.psd1
# BitLocker: controlar el uso de BitLocker en las unidades extraíbles
###############################################################################

@{
  Name             = 'FVE_RdvConfigureBDE'
  Description      = 'BitLocker: controlar el uso de BitLocker en las unidades extraíbles'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE'
  Property         = 'RDVConfigureBDE'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
