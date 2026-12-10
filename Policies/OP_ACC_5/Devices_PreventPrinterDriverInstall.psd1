###############################################################################
# Devices_PreventPrinterDriverInstall.psd1
# Dispositivos: impedir que los usuarios instalen controladores de impresora
###############################################################################

@{
  Name             = 'Devices_PreventPrinterDriverInstall'
  Description      = 'Dispositivos: impedir que los usuarios instalen controladores de impresora'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.4'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Control\Print\Providers\LanMan Print Services\Servers'
  Property         = 'AddPrinterDrivers'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
}
