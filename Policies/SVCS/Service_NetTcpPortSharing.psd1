###############################################################################
# Service_NetTcpPortSharing.psd1
# Uso compartido de puertos Net.Tcp (NetTcpPortSharing)
###############################################################################

@{
  Name          = 'Service_NetTcpPortSharing'
  Description   = 'Uso compartido de puertos Net.Tcp (NetTcpPortSharing)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'NetTcpPortSharing'
  ExpectedValue = 'Disabled'
  Reference     = 'CCN-STIC-599AB25 7.2.2'
  Source        = 'Guía'
}
