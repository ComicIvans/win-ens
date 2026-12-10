###############################################################################
# DomainMember_SealWhenPossible.psd1
# Miembro de dominio: cifrar digitalmente datos de un canal seguro
# (cuando sea posible)
###############################################################################

@{
  Name             = 'DomainMember_SealWhenPossible'
  Description      = 'Miembro de dominio: cifrar digitalmente datos de un canal seguro (cuando sea posible)'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.2'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\Netlogon\Parameters'
  Property         = 'SealSecureChannel'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  AppliesTo        = 'DomainMember'
}
