###############################################################################
# FVE_UseTPMKey.psd1
# BitLocker: no permitir la clave de inicio USB junto con el TPM
###############################################################################

@{
  Name             = 'FVE_UseTPMKey'
  Description      = 'BitLocker: no permitir la clave de inicio USB junto con el TPM'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE'
  Property         = 'UseTPMKey'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
