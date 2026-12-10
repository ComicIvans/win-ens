###############################################################################
# Appx_SolitaireCollection.psd1
# Aplicaciones (Appx) cuyo nombre coincide con '*SolitaireCollection*':
# eliminadas
###############################################################################

@{
  Name             = 'Appx_SolitaireCollection'
  Description      = 'Aplicaciones (Appx) cuyo nombre coincide con ''*SolitaireCollection*'': eliminadas'
  Type             = 'WindowsComponent'
  EnsMeasure       = 'op.exp.2'
  Kind             = 'AppxPackage'
  Pattern          = '*SolitaireCollection*'
  ExpectedValue    = 'Absent'
  ComparisonMethod = 'Absent'
  AccessRisk       = 'IrreversibleRemoval'
  SetNotice        = 'Se eliminarán, para todos los usuarios y del aprovisionamiento de nuevos usuarios, las aplicaciones cuyo nombre coincide con ''*SolitaireCollection*''. La herramienta no puede reinstalarlas. Los patrones de la guía también alcanzan aplicaciones de uso habitual, como Office, Microsoft Store, Correo y Calendario, Teléfono o Cámara: si alguna es necesaria, declara una excepción justificada en PolicyExceptions.'
  Reference        = 'CCN-STIC-599AB25 7.1.3'
  Source           = 'Guía'
}
