###############################################################################
# Firewall_Domain_LogFilePath.psd1
# Firewall, perfil de dominio: ruta del archivo de registro
###############################################################################

@{
  Name             = 'Firewall_Domain_LogFilePath'
  Description      = 'Firewall, perfil de dominio: ruta del archivo de registro'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.1'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile\Logging'
  Property         = 'LogFilePath'
  ValueKind        = 'String'
  ExpectedValue    = '%systemroot%\system32\logfiles\firewall\pfirewall.log'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @('%systemroot%\system32\logfiles\firewall\pfirewall.log')
  Reference        = 'CCN-STIC-599AB25 7.4.2'
  Source           = 'Guía'
}
