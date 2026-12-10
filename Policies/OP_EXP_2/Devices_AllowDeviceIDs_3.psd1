###############################################################################
# Devices_AllowDeviceIDs_3.psd1
# Instalación de dispositivos: identificador permitido n.º 3 (bus de
# dispositivos en modo usuario (raíz))
###############################################################################

@{
  Name             = 'Devices_AllowDeviceIDs_3'
  Description      = 'Instalación de dispositivos: identificador permitido n.º 3 (bus de dispositivos en modo usuario (raíz))'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions\AllowDeviceIDs'
  Property         = '3'
  ValueKind        = 'String'
  ExpectedValue    = 'ROOT\UMBUS'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @('ROOT\UMBUS')
  Reference        = 'CCN-STIC-599AB25 7.5.2'
  Source           = 'Guía'
}
