###############################################################################
# Firewall_Private_DefaultOutboundAction.psd1
# Firewall, perfil privado: acción predeterminada para las conexiones salientes
###############################################################################

@{
  Name             = 'Firewall_Private_DefaultOutboundAction'
  Description      = 'Firewall, perfil privado: acción predeterminada para las conexiones salientes'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.1'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsFirewall\PrivateProfile'
  Property         = 'DefaultOutboundAction'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.4.2'
  Source           = 'Guía'
}
