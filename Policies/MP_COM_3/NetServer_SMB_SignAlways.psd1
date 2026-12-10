###############################################################################
# NetServer_SMB_SignAlways.psd1
# Servidor de red Microsoft: firmar digitalmente las comunicaciones (siempre)
###############################################################################

@{
  Name             = 'NetServer_SMB_SignAlways'
  Description      = 'Servidor de red Microsoft: firmar digitalmente las comunicaciones (siempre)'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.3'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters'
  Property         = 'RequireSecuritySignature'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
}
