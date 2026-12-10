###############################################################################
# Service_BDESVC.psd1
# Servicio Cifrado de unidad BitLocker (BDESVC)
###############################################################################

@{
  Name          = 'Service_BDESVC'
  Description   = 'Servicio Cifrado de unidad BitLocker (BDESVC)'
  Type          = 'Service'
  EnsMeasure    = 'mp.si.2'
  ServiceName   = 'bdesvc'
  ExpectedValue = 'Manual'
  Reference     = 'CCN-STIC-599AB25 7.6.2'
  Source        = 'Guía'
}
