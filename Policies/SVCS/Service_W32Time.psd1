###############################################################################
# Service_W32Time.psd1
# Hora de Windows (W32Time)
###############################################################################

@{
  Name          = 'Service_W32Time'
  Description   = 'Hora de Windows (W32Time)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.8'
  ServiceName   = 'W32Time'
  ExpectedValue = 'Automatic'
}
