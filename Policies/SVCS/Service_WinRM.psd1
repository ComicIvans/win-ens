###############################################################################
# Service_WinRM.psd1
# Administración remota de Windows (WS-Management) (WinRM)
###############################################################################

@{
  Name          = 'Service_WinRM'
  Description   = 'Administración remota de Windows (WS-Management) (WinRM)'
  Type          = 'Service'
  EnsMeasure    = 'op.acc.4'
  ServiceName   = 'WinRM'
  ExpectedValue = 'Automatic'
}
