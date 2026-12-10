###############################################################################
# Service_camsvc.psd1
# Servicio Administrador de funcionalidad de acceso (camsvc)
###############################################################################

@{
  Name          = 'Service_camsvc'
  Description   = 'Servicio Administrador de funcionalidad de acceso (camsvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'camsvc'
  ExpectedValue = 'Manual'
}
