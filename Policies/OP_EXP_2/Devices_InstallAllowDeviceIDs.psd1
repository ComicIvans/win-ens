###############################################################################
# Devices_InstallAllowDeviceIDs.psd1
# Instalación de dispositivos: activar la lista de identificadores de
# dispositivo permitidos
###############################################################################

@{
  Name             = 'Devices_InstallAllowDeviceIDs'
  Description      = 'Instalación de dispositivos: activar la lista de identificadores de dispositivo permitidos'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions'
  Property         = 'AllowDeviceIDs'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.5.2'
  Source           = 'Guía'
}
