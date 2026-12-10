###############################################################################
# FVE_RdvDenyCrossOrg.psd1
# BitLocker: denegar la escritura en unidades extraíbles cifradas por otra
# organización
###############################################################################

@{
  Name             = 'FVE_RdvDenyCrossOrg'
  Description      = 'BitLocker: denegar la escritura en unidades extraíbles cifradas por otra organización'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE'
  Property         = 'RDVDenyCrossOrg'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
