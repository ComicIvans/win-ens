###############################################################################
# Service_DeviceAssociationBrokerSvc_Template.psd1
# Plantilla del servicio por usuario: Agente de asociación de dispositivos
# (DeviceAssociationBrokerSvc)
###############################################################################

@{
  Name               = 'Service_DeviceAssociationBrokerSvc_Template'
  Description        = 'Plantilla del servicio por usuario: Agente de asociación de dispositivos (DeviceAssociationBrokerSvc)'
  Type               = 'Registry'
  EnsMeasure         = 'op.exp.2'
  RequireExistingKey = $true
  Path               = 'HKLM:\System\CurrentControlSet\Services\DeviceAssociationBrokerSvc'
  Property           = 'Start'
  ValueKind          = 'DWord'
  ExpectedValue      = 3
  ComparisonMethod   = 'AllowedValues'
  AllowedValues      = @(3)
  RequiresRestart    = $true
  Reference          = 'CCN-STIC-599AB25 7.2.2'
  Source             = 'Guía'
}
