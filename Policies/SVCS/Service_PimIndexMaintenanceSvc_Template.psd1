###############################################################################
# Service_PimIndexMaintenanceSvc_Template.psd1
# Plantilla del servicio por usuario: Datos de contactos
# (PimIndexMaintenanceSvc)
###############################################################################

@{
  Name               = 'Service_PimIndexMaintenanceSvc_Template'
  Description        = 'Plantilla del servicio por usuario: Datos de contactos (PimIndexMaintenanceSvc)'
  Type               = 'Registry'
  EnsMeasure         = 'op.exp.2'
  RequireExistingKey = $true
  Path               = 'HKLM:\System\CurrentControlSet\Services\PimIndexMaintenanceSvc'
  Property           = 'Start'
  ValueKind          = 'DWord'
  ExpectedValue      = 3
  ComparisonMethod   = 'AllowedValues'
  AllowedValues      = @(3)
  RequiresRestart    = $true
  Reference          = 'CCN-STIC-599AB25 7.2.2'
  Source             = 'Guía'
}
