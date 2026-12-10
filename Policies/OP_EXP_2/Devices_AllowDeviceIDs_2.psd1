###############################################################################
# Devices_AllowDeviceIDs_2.psd1
# Instalación de dispositivos: identificador permitido n.º 2 (bus de Escritorio
# remoto)
###############################################################################

@{
  Name             = 'Devices_AllowDeviceIDs_2'
  Description      = 'Instalación de dispositivos: identificador permitido n.º 2 (bus de Escritorio remoto)'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions\AllowDeviceIDs'
  Property         = '2'
  ValueKind        = 'String'
  ExpectedValue    = 'ROOT\RDPBUS\0000'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @('ROOT\RDPBUS\0000')
  Reference        = 'CCN-STIC-599AB25 7.5.2'
  Source           = 'Guía'
}
