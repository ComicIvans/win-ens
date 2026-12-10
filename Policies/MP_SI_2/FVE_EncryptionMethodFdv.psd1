###############################################################################
# FVE_EncryptionMethodFdv.psd1
# BitLocker: método de cifrado XTS-AES para las unidades de datos fijas
###############################################################################

@{
  Name             = 'FVE_EncryptionMethodFdv'
  Description      = 'BitLocker: método de cifrado XTS-AES para las unidades de datos fijas'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE'
  Property         = 'EncryptionMethodWithXtsFdv'
  ValueKind        = 'DWord'
  ExpectedValue    = 7
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(7)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
