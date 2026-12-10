###############################################################################
# Service_UserDataSvc_Template.psd1
# Plantilla del servicio por usuario: Acceso a datos de usuario (UserDataSvc)
###############################################################################

@{
  Name               = 'Service_UserDataSvc_Template'
  Description        = 'Plantilla del servicio por usuario: Acceso a datos de usuario (UserDataSvc)'
  Type               = 'Registry'
  EnsMeasure         = 'op.exp.2'
  RequireExistingKey = $true
  Path               = 'HKLM:\System\CurrentControlSet\Services\UserDataSvc'
  Property           = 'Start'
  ValueKind          = 'DWord'
  ExpectedValue      = 3
  ComparisonMethod   = 'AllowedValues'
  AllowedValues      = @(3)
  RequiresRestart    = $true
  Reference          = 'CCN-STIC-599AB25 7.2.2'
  Source             = 'Guía'
}
