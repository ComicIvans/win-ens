###############################################################################
# Service_ShellHWDetection.psd1
# Detección de hardware shell (ShellHWDetection)
###############################################################################

@{
  Name          = 'Service_ShellHWDetection'
  Description   = 'Detección de hardware shell (ShellHWDetection)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'ShellHWDetection'
  ExpectedValue = 'Disabled'
}
