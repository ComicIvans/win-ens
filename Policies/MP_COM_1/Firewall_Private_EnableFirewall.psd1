###############################################################################
# Firewall_Private_EnableFirewall.psd1
# Firewall, perfil privado: activar el Firewall de Windows
###############################################################################

@{
  Name             = 'Firewall_Private_EnableFirewall'
  Description      = 'Firewall, perfil privado: activar el Firewall de Windows'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.1'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsFirewall\PrivateProfile'
  Property         = 'EnableFirewall'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.4.2'
  Source           = 'Guía'
}
