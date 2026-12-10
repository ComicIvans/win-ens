###############################################################################
# Devices_AllowDeviceIDs_5.psd1
# Instalación de dispositivos: identificador permitido n.º 5 (teclado de
# Escritorio remoto)
###############################################################################

@{
  Name             = 'Devices_AllowDeviceIDs_5'
  Description      = 'Instalación de dispositivos: identificador permitido n.º 5 (teclado de Escritorio remoto)'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions\AllowDeviceIDs'
  Property         = '5'
  ValueKind        = 'String'
  ExpectedValue    = 'TS_INPT\TS_KBD'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @('TS_INPT\TS_KBD')
  Reference        = 'CCN-STIC-599AB25 7.5.2'
  Source           = 'Guía'
}
