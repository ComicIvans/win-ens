###############################################################################
# Service_NPSMSvc_Template.psd1
# Plantilla del servicio por usuario: Administrador de sesiones multimedia en
# reproducción (NPSMSvc)
###############################################################################

@{
  Name               = 'Service_NPSMSvc_Template'
  Description        = 'Plantilla del servicio por usuario: Administrador de sesiones multimedia en reproducción (NPSMSvc)'
  Type               = 'Registry'
  EnsMeasure         = 'op.exp.2'
  RequireExistingKey = $true
  Path               = 'HKLM:\System\CurrentControlSet\Services\NPSMSvc'
  Property           = 'Start'
  ValueKind          = 'DWord'
  ExpectedValue      = 4
  ComparisonMethod   = 'AllowedValues'
  AllowedValues      = @(4)
  RequiresRestart    = $true
  Reference          = 'CCN-STIC-599AB25 7.2.2'
  Source             = 'Guía'
}
