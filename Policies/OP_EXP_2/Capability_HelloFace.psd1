###############################################################################
# Capability_HelloFace.psd1
# Capacidades de Windows cuyo nombre coincide con '*Hello-Face*': eliminadas
###############################################################################

@{
  Name             = 'Capability_HelloFace'
  Description      = 'Capacidades de Windows cuyo nombre coincide con ''*Hello-Face*'': eliminadas'
  Type             = 'WindowsComponent'
  EnsMeasure       = 'op.exp.2'
  Kind             = 'Capability'
  Pattern          = '*Hello-Face*'
  ExpectedValue    = 'Absent'
  ComparisonMethod = 'Absent'
  AccessRisk       = 'IrreversibleRemoval'
  SetNotice        = 'Se quitarán las capacidades de Windows cuyo nombre coincide con ''*Hello-Face*''. La herramienta no puede reinstalarlas (habría que añadirlas de nuevo desde Características opcionales de Windows).'
  Reference        = 'CCN-STIC-599AB25 7.1.3'
  Source           = 'Guía'
}
