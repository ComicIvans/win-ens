###############################################################################
# FVE_EncryptionMethodRdv.psd1
# BitLocker: método de cifrado para las unidades de datos extraíbles
###############################################################################

@{
  Name             = 'FVE_EncryptionMethodRdv'
  Description      = 'BitLocker: método de cifrado para las unidades de datos extraíbles'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE'
  Property         = 'EncryptionMethodWithXtsRdv'
  ValueKind        = 'DWord'
  ExpectedValue    = 4
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(4)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
