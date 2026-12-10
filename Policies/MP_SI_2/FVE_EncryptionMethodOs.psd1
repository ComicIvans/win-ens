###############################################################################
# FVE_EncryptionMethodOs.psd1
# BitLocker: método de cifrado XTS-AES para la unidad del sistema operativo
###############################################################################

@{
  Name             = 'FVE_EncryptionMethodOs'
  Description      = 'BitLocker: método de cifrado XTS-AES para la unidad del sistema operativo'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE'
  Property         = 'EncryptionMethodWithXtsOs'
  ValueKind        = 'DWord'
  ExpectedValue    = 7
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(7)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
