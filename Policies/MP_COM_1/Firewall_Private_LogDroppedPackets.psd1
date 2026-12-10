###############################################################################
# Firewall_Private_LogDroppedPackets.psd1
# Firewall, perfil privado: registrar los paquetes descartados
###############################################################################

@{
  Name             = 'Firewall_Private_LogDroppedPackets'
  Description      = 'Firewall, perfil privado: registrar los paquetes descartados'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.1'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsFirewall\PrivateProfile\Logging'
  Property         = 'LogDroppedPackets'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.4.2'
  Source           = 'Guía'
}
