###############################################################################
# Service_wuauserv.psd1
# Windows Update (wuauserv)
###############################################################################

@{
  Name          = 'Service_wuauserv'
  Description   = 'Windows Update (wuauserv)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.4'
  ServiceName   = 'wuauserv'
  ExpectedValue = 'Manual'
  Reference     = 'CCN-STIC-599AB25 7.7.2'
  Source        = 'Guía'
}
