###############################################################################
# DomainMember_SignWhenPossible.psd1
# Miembro de dominio: firmar digitalmente datos de un canal seguro
# (cuando sea posible)
###############################################################################

@{
  Name             = 'DomainMember_SignWhenPossible'
  Description      = 'Miembro de dominio: firmar digitalmente datos de un canal seguro (cuando sea posible)'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.3'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\Netlogon\Parameters'
  Property         = 'SignSecureChannel'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  AppliesTo        = 'DomainMember'
}
