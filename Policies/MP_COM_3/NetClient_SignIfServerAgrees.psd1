###############################################################################
# NetClient_SignIfServerAgrees.psd1
# Cliente de redes de Microsoft: firmar digitalmente las comunicaciones
# (si el servidor lo permite)
###############################################################################

@{
  Name             = 'NetClient_SignIfServerAgrees'
  Description      = 'Cliente de redes de Microsoft: firmar digitalmente las comunicaciones (si el servidor lo permite)'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.3'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters'
  Property         = 'EnableSecuritySignature'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
}
