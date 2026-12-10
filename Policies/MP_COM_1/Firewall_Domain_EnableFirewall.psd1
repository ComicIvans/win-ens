###############################################################################
# Firewall_Domain_EnableFirewall.psd1
# Firewall, perfil de dominio: activar el Firewall de Windows
###############################################################################

@{
  Name             = 'Firewall_Domain_EnableFirewall'
  Description      = 'Firewall, perfil de dominio: activar el Firewall de Windows'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.1'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile'
  Property         = 'EnableFirewall'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.4.2'
  Source           = 'Guía'
}
