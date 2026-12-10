###############################################################################
# Service_MessagingService_Template.psd1
# Plantilla del servicio por usuario: Mensajería (SMS) (MessagingService)
###############################################################################

@{
  Name               = 'Service_MessagingService_Template'
  Description        = 'Plantilla del servicio por usuario: Mensajería (SMS) (MessagingService)'
  Type               = 'Registry'
  EnsMeasure         = 'op.exp.2'
  RequireExistingKey = $true
  Path               = 'HKLM:\System\CurrentControlSet\Services\MessagingService'
  Property           = 'Start'
  ValueKind          = 'DWord'
  ExpectedValue      = 4
  ComparisonMethod   = 'AllowedValues'
  AllowedValues      = @(4)
  RequiresRestart    = $true
  Reference          = 'CCN-STIC-599AB25 7.2.2'
  Source             = 'Guía'
}
