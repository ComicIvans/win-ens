###############################################################################
# Devices_InstallAllowRemoteRPC.psd1
# Instalación de dispositivos: no permitir la instalación remota mediante RPC
###############################################################################

@{
  Name             = 'Devices_InstallAllowRemoteRPC'
  Description      = 'Instalación de dispositivos: no permitir la instalación remota mediante RPC'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\DeviceInstall\Settings'
  Property         = 'AllowRemoteRPC'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.5.2'
  Source           = 'Guía'
}
