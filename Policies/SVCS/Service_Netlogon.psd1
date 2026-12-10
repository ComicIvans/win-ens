###############################################################################
# Service_Netlogon.psd1
# Net Logon (Netlogon)
###############################################################################

@{
  Name          = 'Service_Netlogon'
  Description   = 'Net Logon (Netlogon)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'Netlogon'
  ExpectedValue = 'Disabled'
}
