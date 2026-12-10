###############################################################################
# NetSec_AllowPKU2UInternetIdentities.psd1
# Seguridad de red: permitir solicitudes de autenticación PKU2U a este equipo
#para usar identidades en Internet
###############################################################################

@{
  Name             = 'NetSec_AllowPKU2UInternetIdentities'
  Description      = 'Seguridad de red: permitir solicitudes de autenticación PKU2U a este equipo para usar identidades en Internet'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.6'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa\pku2u'
  Property         = 'AllowOnlineID'
  ExpectedValue    = 0
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
}
