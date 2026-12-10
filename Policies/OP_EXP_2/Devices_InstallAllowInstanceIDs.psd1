###############################################################################
# Devices_InstallAllowInstanceIDs.psd1
# Instalación de dispositivos: activar la lista de identificadores de instancia
# permitidos
###############################################################################

@{
  Name             = 'Devices_InstallAllowInstanceIDs'
  Description      = 'Instalación de dispositivos: activar la lista de identificadores de instancia permitidos'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions'
  Property         = 'AllowInstanceIDs'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.5.2'
  Source           = 'Guía'
}
