###############################################################################
# FVE_UseTPMKeyPIN.psd1
# BitLocker: no permitir la clave de inicio USB y PIN junto con el TPM
###############################################################################

@{
  Name             = 'FVE_UseTPMKeyPIN'
  Description      = 'BitLocker: no permitir la clave de inicio USB y PIN junto con el TPM'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE'
  Property         = 'UseTPMKeyPIN'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
