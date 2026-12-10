###############################################################################
# Service_UdkUserSvc_Template.psd1
# Plantilla del servicio por usuario: Udk (componentes del shell) (UdkUserSvc)
###############################################################################

@{
  Name               = 'Service_UdkUserSvc_Template'
  Description        = 'Plantilla del servicio por usuario: Udk (componentes del shell) (UdkUserSvc)'
  Type               = 'Registry'
  EnsMeasure         = 'op.exp.2'
  RequireExistingKey = $true
  Path               = 'HKLM:\System\CurrentControlSet\Services\UdkUserSvc'
  Property           = 'Start'
  ValueKind          = 'DWord'
  ExpectedValue      = 3
  ComparisonMethod   = 'AllowedValues'
  AllowedValues      = @(3)
  RequiresRestart    = $true
  Reference          = 'CCN-STIC-599AB25 7.2.2'
  Source             = 'Guía'
}
