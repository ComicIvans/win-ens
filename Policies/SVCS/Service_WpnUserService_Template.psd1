###############################################################################
# Service_WpnUserService_Template.psd1
# Plantilla del servicio por usuario: Notificaciones de inserción de Windows
# (WpnUserService)
###############################################################################

@{
  Name               = 'Service_WpnUserService_Template'
  Description        = 'Plantilla del servicio por usuario: Notificaciones de inserción de Windows (WpnUserService)'
  Type               = 'Registry'
  EnsMeasure         = 'op.exp.2'
  RequireExistingKey = $true
  Path               = 'HKLM:\System\CurrentControlSet\Services\WpnUserService'
  Property           = 'Start'
  ValueKind          = 'DWord'
  ExpectedValue      = 2
  ComparisonMethod   = 'AllowedValues'
  AllowedValues      = @(2)
  RequiresRestart    = $true
  Reference          = 'CCN-STIC-599AB25 7.2.2'
  Source             = 'Guía'
}
