###############################################################################
# Devices_RemovableStorageDenyAll.psd1
# Almacenamiento extraíble: denegación de acceso a todas las clases de
# almacenamiento extraíble
###############################################################################

@{
  Name             = 'Devices_RemovableStorageDenyAll'
  Description      = 'Almacenamiento extraíble: denegación de acceso a todas las clases de almacenamiento extraíble'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\RemovableStorageDevices'
  Property         = 'Deny_All'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.5.2'
  Source           = 'Guía'
}
