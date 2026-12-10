###############################################################################
# Service_CDPUserSvc_Template.psd1
# Plantilla del servicio por usuario: Plataforma de dispositivos conectados
# (CDPUserSvc)
###############################################################################

@{
  Name               = 'Service_CDPUserSvc_Template'
  Description        = 'Plantilla del servicio por usuario: Plataforma de dispositivos conectados (CDPUserSvc)'
  Type               = 'Registry'
  EnsMeasure         = 'op.exp.2'
  RequireExistingKey = $true
  Path               = 'HKLM:\System\CurrentControlSet\Services\CDPUserSvc'
  Property           = 'Start'
  ValueKind          = 'DWord'
  ExpectedValue      = 2
  ComparisonMethod   = 'AllowedValues'
  AllowedValues      = @(2)
  RequiresRestart    = $true
  Reference          = 'CCN-STIC-599AB25 7.2.2'
  Source             = 'Guía'
}
