###############################################################################
# Service_StiSvc.psd1
# Adquisición de imágenes de Windows (WIA) (StiSvc)
###############################################################################

@{
  Name          = 'Service_StiSvc'
  Description   = 'Adquisición de imágenes de Windows (WIA) (StiSvc)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'StiSvc'
  ExpectedValue = 'Manual'
}
