###############################################################################
# Service_UsoSvc.psd1
# Servicio orquestador de actualizaciones (UsoSvc)
#
# Sustituye a la política del catálogo (Policies) en el perfil ENS_599AB25: el
# paquete fija el tipo de inicio Manual; el catálogo compartido, Automatic. El
# valor de los perfiles heredados no cambia.
###############################################################################

@{
  Name          = 'Service_UsoSvc'
  Description   = 'Servicio orquestador de actualizaciones (UsoSvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.4'
  ServiceName   = 'UsoSvc'
  ExpectedValue = 'Manual'
  Reference     = 'CCN-STIC-599AB25 7.7.2'
  Source        = 'Guía'
}
