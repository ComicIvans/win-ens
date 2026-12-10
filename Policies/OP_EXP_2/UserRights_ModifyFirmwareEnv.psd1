###############################################################################
# UserRights_ModifyFirmwareEnv.psd1
# Modificar valores de entorno firmware
###############################################################################

@{
  Name             = 'UserRights_ModifyFirmwareEnv'
  Description      = 'Modificar valores de entorno firmware'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeSystemEnvironmentPrivilege'
  ExpectedValue    = @('*S-1-5-32-544')
  ComparisonMethod = 'PrivilegeSet'
}
