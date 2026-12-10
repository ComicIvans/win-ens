###############################################################################
# Service_FontCache.psd1
# Servicio de caché de fuentes de Windows (FontCache)
###############################################################################

@{
  Name          = 'Service_FontCache'
  Description   = 'Servicio de caché de fuentes de Windows (FontCache)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'FontCache'
  ExpectedValue = 'Disabled'
}
