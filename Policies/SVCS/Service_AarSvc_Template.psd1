###############################################################################
# Service_AarSvc_Template.psd1
# Plantilla del servicio por usuario: Agent Activation Runtime (asistentes de
# voz) (AarSvc)
###############################################################################

@{
  Name               = 'Service_AarSvc_Template'
  Description        = 'Plantilla del servicio por usuario: Agent Activation Runtime (asistentes de voz) (AarSvc)'
  Type               = 'Registry'
  EnsMeasure         = 'op.exp.2'
  RequireExistingKey = $true
  Path               = 'HKLM:\System\CurrentControlSet\Services\AarSvc'
  Property           = 'Start'
  ValueKind          = 'DWord'
  ExpectedValue      = 4
  ComparisonMethod   = 'AllowedValues'
  AllowedValues      = @(4)
  RequiresRestart    = $true
  Reference          = 'CCN-STIC-599AB25 7.2.2'
  Source             = 'Guía'
}
