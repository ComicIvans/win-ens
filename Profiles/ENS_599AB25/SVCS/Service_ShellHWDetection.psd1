###############################################################################
# Service_ShellHWDetection.psd1
# Detección de hardware shell (ShellHWDetection)
#
# Sustituye a la política del catálogo (Policies) en el perfil ENS_599AB25: el
# paquete fija el tipo de inicio Automatic; el catálogo compartido, Disabled.
# El valor de los perfiles heredados no cambia.
###############################################################################

@{
  Name          = 'Service_ShellHWDetection'
  Description   = 'Detección de hardware shell (ShellHWDetection)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'ShellHWDetection'
  ExpectedValue = 'Automatic'
  Reference     = 'CCN-STIC-599AB25 7.6.2'
  Source        = 'Guía'
}
