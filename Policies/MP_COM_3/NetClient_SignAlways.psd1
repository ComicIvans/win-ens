###############################################################################
# NetClient_SignAlways.psd1
# Cliente de redes de Microsoft: firmar digitalmente las comunicaciones (siempre)
###############################################################################

@{
  Name             = 'NetClient_SignAlways'
  Description      = 'Cliente de redes de Microsoft: firmar digitalmente las comunicaciones (siempre)'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.3'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters'
  Property         = 'RequireSecuritySignature'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
}
