###############################################################################
# FVE_EncryptionMethodNoDiffuser.psd1
# BitLocker: método de cifrado de la directiva para versiones anteriores de
# Windows
###############################################################################

@{
  Name             = 'FVE_EncryptionMethodNoDiffuser'
  Description      = 'BitLocker: método de cifrado de la directiva para versiones anteriores de Windows'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE'
  Property         = 'EncryptionMethodNoDiffuser'
  ValueKind        = 'DWord'
  ExpectedValue    = 4
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(4)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
