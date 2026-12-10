###############################################################################
# Service_P9RdrService_Template.psd1
# Plantilla del servicio por usuario: Redirector Plan 9 (archivos de WSL)
# (P9RdrService)
###############################################################################

@{
  Name               = 'Service_P9RdrService_Template'
  Description        = 'Plantilla del servicio por usuario: Redirector Plan 9 (archivos de WSL) (P9RdrService)'
  Type               = 'Registry'
  EnsMeasure         = 'op.exp.2'
  RequireExistingKey = $true
  Path               = 'HKLM:\System\CurrentControlSet\Services\P9RdrService'
  Property           = 'Start'
  ValueKind          = 'DWord'
  ExpectedValue      = 4
  ComparisonMethod   = 'AllowedValues'
  AllowedValues      = @(4)
  RequiresRestart    = $true
  Reference          = 'CCN-STIC-599AB25 7.2.2'
  Source             = 'Guía'
}
