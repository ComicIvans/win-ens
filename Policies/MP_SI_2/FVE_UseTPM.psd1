###############################################################################
# FVE_UseTPM.psd1
# BitLocker: no permitir el inicio solo con TPM
###############################################################################

@{
  Name             = 'FVE_UseTPM'
  Description      = 'BitLocker: no permitir el inicio solo con TPM'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE'
  Property         = 'UseTPM'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
