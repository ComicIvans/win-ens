###############################################################################
# Firewall_Private_LogSuccessfulConnections.psd1
# Firewall, perfil privado: registrar las conexiones correctas
###############################################################################

@{
  Name             = 'Firewall_Private_LogSuccessfulConnections'
  Description      = 'Firewall, perfil privado: registrar las conexiones correctas'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.1'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsFirewall\PrivateProfile\Logging'
  Property         = 'LogSuccessfulConnections'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.4.2'
  Source           = 'Guía'
}
