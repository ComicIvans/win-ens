###############################################################################
# FVE_RdvDenyWriteAccess.psd1
# BitLocker: denegar la escritura en unidades extraíbles no protegidas con
# BitLocker
###############################################################################

@{
  Name             = 'FVE_RdvDenyWriteAccess'
  Description      = 'BitLocker: denegar la escritura en unidades extraíbles no protegidas con BitLocker'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\System\CurrentControlSet\Policies\Microsoft\FVE'
  Property         = 'RDVDenyWriteAccess'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  SetNotice        = 'Las unidades USB y demás unidades extraíbles sin BitLocker pasan a ser de solo lectura hasta que se cifren. Para copiar archivos a una de ellas hay que cifrarla antes con BitLocker.'
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
