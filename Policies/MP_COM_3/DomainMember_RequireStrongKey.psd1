###############################################################################
# DomainMember_RequireStrongKey.psd1
# Miembro de dominio: requerir clave de sesión segura
# (Windows 2000 o posterior)
###############################################################################

@{
  Name             = 'DomainMember_RequireStrongKey'
  Description      = 'Miembro de dominio: requerir clave de sesión segura (Windows 2000 o posterior)'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.3'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\Netlogon\Parameters'
  Property         = 'RequireStrongKey'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  AppliesTo        = 'DomainMember'
}
