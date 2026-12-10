###############################################################################
# Devices_AllowDeviceIDs_4.psd1
# Instalación de dispositivos: identificador permitido n.º 4 (bus de
# dispositivos en modo usuario)
###############################################################################

@{
  Name             = 'Devices_AllowDeviceIDs_4'
  Description      = 'Instalación de dispositivos: identificador permitido n.º 4 (bus de dispositivos en modo usuario)'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions\AllowDeviceIDs'
  Property         = '4'
  ValueKind        = 'String'
  ExpectedValue    = 'UMB\UMBUS'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @('UMB\UMBUS')
  Reference        = 'CCN-STIC-599AB25 7.5.2'
  Source           = 'Guía'
}
