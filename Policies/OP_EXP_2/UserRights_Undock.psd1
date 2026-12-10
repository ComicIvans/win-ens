###############################################################################
# UserRights_Undock.psd1
# Quitar equipo de la estación de acoplamiento
###############################################################################

@{
  Name             = 'UserRights_Undock'
  Description      = 'Quitar equipo de la estación de acoplamiento'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeUndockPrivilege'
  ExpectedValue    = @('*S-1-5-32-544')
  ComparisonMethod = 'PrivilegeSet'
}
