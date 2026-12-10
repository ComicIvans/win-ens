###############################################################################
# Firewall_Public_EnableFirewall.psd1
# Firewall, perfil público: activar el Firewall de Windows
###############################################################################

@{
  Name             = 'Firewall_Public_EnableFirewall'
  Description      = 'Firewall, perfil público: activar el Firewall de Windows'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.1'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsFirewall\PublicProfile'
  Property         = 'EnableFirewall'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.4.2'
  Source           = 'Guía'
}
