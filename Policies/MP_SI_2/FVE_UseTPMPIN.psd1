###############################################################################
# FVE_UseTPMPIN.psd1
# BitLocker: requerir PIN de inicio junto con el TPM
###############################################################################

@{
  Name             = 'FVE_UseTPMPIN'
  Description      = 'BitLocker: requerir PIN de inicio junto con el TPM'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE'
  Property         = 'UseTPMPIN'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
