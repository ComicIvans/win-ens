###############################################################################
# Service_CaptureService_Template.psd1
# Plantilla del servicio por usuario: Captura de pantalla (OneCore)
# (CaptureService)
###############################################################################

@{
  Name               = 'Service_CaptureService_Template'
  Description        = 'Plantilla del servicio por usuario: Captura de pantalla (OneCore) (CaptureService)'
  Type               = 'Registry'
  EnsMeasure         = 'op.exp.2'
  RequireExistingKey = $true
  Path               = 'HKLM:\System\CurrentControlSet\Services\CaptureService'
  Property           = 'Start'
  ValueKind          = 'DWord'
  ExpectedValue      = 3
  ComparisonMethod   = 'AllowedValues'
  AllowedValues      = @(3)
  RequiresRestart    = $true
  Reference          = 'CCN-STIC-599AB25 7.2.2'
  Source             = 'Guía'
}
