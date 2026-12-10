###############################################################################
# Service_OneSyncSvc_Template.psd1
# Plantilla del servicio por usuario: Sincronización de cuentas y datos
# (OneSyncSvc)
###############################################################################

@{
  Name               = 'Service_OneSyncSvc_Template'
  Description        = 'Plantilla del servicio por usuario: Sincronización de cuentas y datos (OneSyncSvc)'
  Type               = 'Registry'
  EnsMeasure         = 'op.exp.2'
  RequireExistingKey = $true
  Path               = 'HKLM:\System\CurrentControlSet\Services\OneSyncSvc'
  Property           = 'Start'
  ValueKind          = 'DWord'
  ExpectedValue      = 2
  ComparisonMethod   = 'AllowedValues'
  AllowedValues      = @(2)
  RequiresRestart    = $true
  Reference          = 'CCN-STIC-599AB25 7.2.2'
  Source             = 'Guía'
}
