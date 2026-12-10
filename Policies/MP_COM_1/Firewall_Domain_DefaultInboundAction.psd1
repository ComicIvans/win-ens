###############################################################################
# Firewall_Domain_DefaultInboundAction.psd1
# Firewall, perfil de dominio: acción predeterminada para las conexiones
# entrantes
###############################################################################

@{
  Name             = 'Firewall_Domain_DefaultInboundAction'
  Description      = 'Firewall, perfil de dominio: acción predeterminada para las conexiones entrantes'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.1'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile'
  Property         = 'DefaultInboundAction'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  AccessRisk       = 'RemoteAccess'
  Reference        = 'CCN-STIC-599AB25 7.4.2'
  Source           = 'Guía'
}
