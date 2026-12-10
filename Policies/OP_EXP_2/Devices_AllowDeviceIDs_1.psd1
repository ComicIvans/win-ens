###############################################################################
# Devices_AllowDeviceIDs_1.psd1
# Instalación de dispositivos: identificador permitido n.º 1 (pantalla
# indirecta de Escritorio remoto)
###############################################################################

@{
  Name             = 'Devices_AllowDeviceIDs_1'
  Description      = 'Instalación de dispositivos: identificador permitido n.º 1 (pantalla indirecta de Escritorio remoto)'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions\AllowDeviceIDs'
  Property         = '1'
  ValueKind        = 'String'
  ExpectedValue    = 'RdpIdd_IndirectDisplay'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @('RdpIdd_IndirectDisplay')
  Reference        = 'CCN-STIC-599AB25 7.5.2'
  Source           = 'Guía'
}
