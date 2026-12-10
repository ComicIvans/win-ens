###############################################################################
# Capability_MediaPlayer.psd1
# Capacidades de Windows cuyo nombre coincide con '*MediaPlayer*': eliminadas
###############################################################################

@{
  Name             = 'Capability_MediaPlayer'
  Description      = 'Capacidades de Windows cuyo nombre coincide con ''*MediaPlayer*'': eliminadas'
  Type             = 'WindowsComponent'
  EnsMeasure       = 'op.exp.2'
  Kind             = 'Capability'
  Pattern          = '*MediaPlayer*'
  ExpectedValue    = 'Absent'
  ComparisonMethod = 'Absent'
  AccessRisk       = 'IrreversibleRemoval'
  SetNotice        = 'Se quitarán las capacidades de Windows cuyo nombre coincide con ''*MediaPlayer*''. La herramienta no puede reinstalarlas (habría que añadirlas de nuevo desde Características opcionales de Windows).'
  Reference        = 'CCN-STIC-599AB25 7.1.3'
  Source           = 'Guía'
}
