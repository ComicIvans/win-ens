###############################################################################
# Appx_MixedReality.psd1
# Aplicaciones (Appx) cuyo nombre coincide con '*MixedReality*': eliminadas
###############################################################################

@{
  Name             = 'Appx_MixedReality'
  Description      = 'Aplicaciones (Appx) cuyo nombre coincide con ''*MixedReality*'': eliminadas'
  Type             = 'WindowsComponent'
  EnsMeasure       = 'op.exp.2'
  Kind             = 'AppxPackage'
  Pattern          = '*MixedReality*'
  ExpectedValue    = 'Absent'
  ComparisonMethod = 'Absent'
  AccessRisk       = 'IrreversibleRemoval'
  SetNotice        = 'Se eliminarán, para todos los usuarios y del aprovisionamiento de nuevos usuarios, las aplicaciones cuyo nombre coincide con ''*MixedReality*''. La herramienta no puede reinstalarlas. Los patrones de la guía también alcanzan aplicaciones de uso habitual, como Office, Microsoft Store, Correo y Calendario, Teléfono o Cámara: si alguna es necesaria, declara una excepción justificada en PolicyExceptions.'
  Reference        = 'CCN-STIC-599AB25 7.1.3'
  Source           = 'Guía'
}
