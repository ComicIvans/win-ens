###############################################################################
# Service_BcastDVRUserService_Template.psd1
# Plantilla del servicio por usuario: Difusión y Game DVR (BcastDVRUserService)
###############################################################################

@{
  Name               = 'Service_BcastDVRUserService_Template'
  Description        = 'Plantilla del servicio por usuario: Difusión y Game DVR (BcastDVRUserService)'
  Type               = 'Registry'
  EnsMeasure         = 'op.exp.2'
  RequireExistingKey = $true
  Path               = 'HKLM:\System\CurrentControlSet\Services\BcastDVRUserService'
  Property           = 'Start'
  ValueKind          = 'DWord'
  ExpectedValue      = 4
  ComparisonMethod   = 'AllowedValues'
  AllowedValues      = @(4)
  RequiresRestart    = $true
  Reference          = 'CCN-STIC-599AB25 7.2.2'
  Source             = 'Guía'
}
