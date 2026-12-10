###############################################################################
# Firewall_Domain_LogSuccessfulConnections.psd1
# Firewall, perfil de dominio: registrar las conexiones correctas
###############################################################################

@{
  Name             = 'Firewall_Domain_LogSuccessfulConnections'
  Description      = 'Firewall, perfil de dominio: registrar las conexiones correctas'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.1'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile\Logging'
  Property         = 'LogSuccessfulConnections'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.4.2'
  Source           = 'Guía'
}
