###############################################################################
# Service_UnistoreSvc_Template.psd1
# Plantilla del servicio por usuario: Almacenamiento de datos de usuario
# (UnistoreSvc)
###############################################################################

@{
  Name               = 'Service_UnistoreSvc_Template'
  Description        = 'Plantilla del servicio por usuario: Almacenamiento de datos de usuario (UnistoreSvc)'
  Type               = 'Registry'
  EnsMeasure         = 'op.exp.2'
  RequireExistingKey = $true
  Path               = 'HKLM:\System\CurrentControlSet\Services\UnistoreSvc'
  Property           = 'Start'
  ValueKind          = 'DWord'
  ExpectedValue      = 3
  ComparisonMethod   = 'AllowedValues'
  AllowedValues      = @(3)
  RequiresRestart    = $true
  Reference          = 'CCN-STIC-599AB25 7.2.2'
  Source             = 'Guía'
}
