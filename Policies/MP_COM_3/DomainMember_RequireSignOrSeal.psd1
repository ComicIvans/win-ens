###############################################################################
# DomainMember_RequireSignOrSeal.psd1
# Miembro de dominio: cifrar o firmar digitalmente datos de un canal
# seguro (siempre)
###############################################################################

@{
  Name             = 'DomainMember_RequireSignOrSeal'
  Description      = 'Miembro de dominio: cifrar o firmar digitalmente datos de un canal seguro (siempre)'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.3'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\Netlogon\Parameters'
  Property         = 'RequireSignOrSeal'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  AppliesTo        = 'DomainMember'
}
