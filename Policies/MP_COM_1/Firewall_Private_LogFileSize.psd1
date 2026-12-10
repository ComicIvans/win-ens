###############################################################################
# Firewall_Private_LogFileSize.psd1
# Firewall, perfil privado: tamaño mínimo del archivo de registro (KB)
###############################################################################

@{
  Name             = 'Firewall_Private_LogFileSize'
  Description      = 'Firewall, perfil privado: tamaño mínimo del archivo de registro (KB)'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.1'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsFirewall\PrivateProfile\Logging'
  Property         = 'LogFileSize'
  ValueKind        = 'DWord'
  ExpectedValue    = 4096
  ComparisonMethod = 'GreaterOrEqual'
  Reference        = 'CCN-STIC-599AB25 7.4.2'
  Source           = 'Guía'
}
