###############################################################################
# Service_BluetoothUserService_Template.psd1
# Plantilla del servicio por usuario: Soporte técnico de usuario de Bluetooth
# (BluetoothUserService)
###############################################################################

@{
  Name               = 'Service_BluetoothUserService_Template'
  Description        = 'Plantilla del servicio por usuario: Soporte técnico de usuario de Bluetooth (BluetoothUserService)'
  Type               = 'Registry'
  EnsMeasure         = 'op.exp.2'
  RequireExistingKey = $true
  Path               = 'HKLM:\System\CurrentControlSet\Services\BluetoothUserService'
  Property           = 'Start'
  ValueKind          = 'DWord'
  ExpectedValue      = 2
  ComparisonMethod   = 'AllowedValues'
  AllowedValues      = @(2)
  RequiresRestart    = $true
  Reference          = 'CCN-STIC-599AB25 7.2.2'
  Source             = 'Guía'
}
