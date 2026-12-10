###############################################################################
# Firewall_Domain_DefaultOutboundAction.psd1
# Firewall, perfil de dominio: acción predeterminada para las conexiones
# salientes
###############################################################################

@{
  Name             = 'Firewall_Domain_DefaultOutboundAction'
  Description      = 'Firewall, perfil de dominio: acción predeterminada para las conexiones salientes'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.1'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile'
  Property         = 'DefaultOutboundAction'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.4.2'
  Source           = 'Guía'
}
