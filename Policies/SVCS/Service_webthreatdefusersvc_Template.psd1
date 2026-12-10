###############################################################################
# Service_webthreatdefusersvc_Template.psd1
# Plantilla del servicio por usuario: Protección contra amenazas web
# (webthreatdefusersvc)
###############################################################################

@{
  Name               = 'Service_webthreatdefusersvc_Template'
  Description        = 'Plantilla del servicio por usuario: Protección contra amenazas web (webthreatdefusersvc)'
  Type               = 'Registry'
  EnsMeasure         = 'op.exp.2'
  RequireExistingKey = $true
  Path               = 'HKLM:\System\CurrentControlSet\Services\webthreatdefusersvc'
  Property           = 'Start'
  ValueKind          = 'DWord'
  ExpectedValue      = 2
  ComparisonMethod   = 'AllowedValues'
  AllowedValues      = @(2)
  RequiresRestart    = $true
  Reference          = 'CCN-STIC-599AB25 7.2.2'
  Source             = 'Guía'
}
