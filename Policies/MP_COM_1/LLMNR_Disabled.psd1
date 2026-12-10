###############################################################################
# LLMNR_Disabled.psd1
# Cliente DNS: desactivar la resolución de nombres de multidifusión (LLMNR)
###############################################################################

@{
  Name             = 'LLMNR_Disabled'
  Description      = 'Cliente DNS: desactivar la resolución de nombres de multidifusión (LLMNR)'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.1'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient'
  Property         = 'EnableMulticast'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'Microsoft: Policy CSP ADMX_DnsClient (Turn off multicast name resolution)'
  Source           = 'Extensión'
}
