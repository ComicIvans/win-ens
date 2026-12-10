###############################################################################
# Devices_AllowDeviceIDs_6.psd1
# Instalación de dispositivos: identificador permitido n.º 6 (ratón de
# Escritorio remoto)
###############################################################################

@{
  Name             = 'Devices_AllowDeviceIDs_6'
  Description      = 'Instalación de dispositivos: identificador permitido n.º 6 (ratón de Escritorio remoto)'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions\AllowDeviceIDs'
  Property         = '6'
  ValueKind        = 'String'
  ExpectedValue    = 'TS_INPT\TS_MOU'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @('TS_INPT\TS_MOU')
  Reference        = 'CCN-STIC-599AB25 7.5.2'
  Source           = 'Guía'
}
