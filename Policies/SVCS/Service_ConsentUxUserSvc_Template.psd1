###############################################################################
# Service_ConsentUxUserSvc_Template.psd1
# Plantilla del servicio por usuario: ConsentUX (emparejamiento de
# dispositivos) (ConsentUxUserSvc)
###############################################################################

@{
  Name               = 'Service_ConsentUxUserSvc_Template'
  Description        = 'Plantilla del servicio por usuario: ConsentUX (emparejamiento de dispositivos) (ConsentUxUserSvc)'
  Type               = 'Registry'
  EnsMeasure         = 'op.exp.2'
  RequireExistingKey = $true
  Path               = 'HKLM:\System\CurrentControlSet\Services\ConsentUxUserSvc'
  Property           = 'Start'
  ValueKind          = 'DWord'
  ExpectedValue      = 3
  ComparisonMethod   = 'AllowedValues'
  AllowedValues      = @(3)
  RequiresRestart    = $true
  Reference          = 'CCN-STIC-599AB25 7.2.2'
  Source             = 'Guía'
}
