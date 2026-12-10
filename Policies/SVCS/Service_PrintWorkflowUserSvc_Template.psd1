###############################################################################
# Service_PrintWorkflowUserSvc_Template.psd1
# Plantilla del servicio por usuario: Flujo de trabajo de impresión
# (PrintWorkflowUserSvc)
###############################################################################

@{
  Name               = 'Service_PrintWorkflowUserSvc_Template'
  Description        = 'Plantilla del servicio por usuario: Flujo de trabajo de impresión (PrintWorkflowUserSvc)'
  Type               = 'Registry'
  EnsMeasure         = 'op.exp.2'
  RequireExistingKey = $true
  Path               = 'HKLM:\System\CurrentControlSet\Services\PrintWorkflowUserSvc'
  Property           = 'Start'
  ValueKind          = 'DWord'
  ExpectedValue      = 3
  ComparisonMethod   = 'AllowedValues'
  AllowedValues      = @(3)
  RequiresRestart    = $true
  Reference          = 'CCN-STIC-599AB25 7.2.2'
  Source             = 'Guía'
}
