###############################################################################
# Capability_QuickAssist.psd1
# Capacidades de Windows cuyo nombre coincide con '*QuickAssist*': eliminadas
###############################################################################

@{
  Name             = 'Capability_QuickAssist'
  Description      = 'Capacidades de Windows cuyo nombre coincide con ''*QuickAssist*'': eliminadas'
  Type             = 'WindowsComponent'
  EnsMeasure       = 'op.exp.2'
  Kind             = 'Capability'
  Pattern          = '*QuickAssist*'
  ExpectedValue    = 'Absent'
  ComparisonMethod = 'Absent'
  AccessRisk       = 'IrreversibleRemoval'
  SetNotice        = 'Se quitarán las capacidades de Windows cuyo nombre coincide con ''*QuickAssist*''. La herramienta no puede reinstalarlas (habría que añadirlas de nuevo desde Características opcionales de Windows).'
  Reference        = 'CCN-STIC-599AB25 7.1.3'
  Source           = 'Guía'
}
