###############################################################################
# UserRights_LoadUnloadDrivers.psd1
# Cargar y descargar controladores de dispositivo
###############################################################################

@{
  Name             = 'UserRights_LoadUnloadDrivers'
  Description      = 'Cargar y descargar controladores de dispositivo'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeLoadDriverPrivilege'
  ExpectedValue    = @('*S-1-5-32-544')
  ComparisonMethod = 'PrivilegeSet'
}
