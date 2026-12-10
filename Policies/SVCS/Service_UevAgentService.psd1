###############################################################################
# Service_UevAgentService.psd1
# Virtualización de la experiencia de usuario (UevAgentService)
###############################################################################

@{
  Name          = 'Service_UevAgentService'
  Description   = 'Virtualización de la experiencia de usuario (UevAgentService)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'UevAgentService'
  ExpectedValue = 'Disabled'
  Reference     = 'CCN-STIC-599AB25 7.2.2'
  Source        = 'Guía'
}
