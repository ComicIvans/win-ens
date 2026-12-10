###############################################################################
# Devices_InstallAllowAdminInstall.psd1
# Instalación de dispositivos: permitir que los administradores omitan las
# restricciones de instalación
###############################################################################

@{
  Name             = 'Devices_InstallAllowAdminInstall'
  Description      = 'Instalación de dispositivos: permitir que los administradores omitan las restricciones de instalación'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions'
  Property         = 'AllowAdminInstall'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.5.2'
  Source           = 'Guía'
}
