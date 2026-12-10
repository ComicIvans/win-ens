###############################################################################
# UserRights_ProfileSingleProcess.psd1
# Generar perfiles de un solo proceso
###############################################################################

@{
  Name             = 'UserRights_ProfileSingleProcess'
  Description      = 'Generar perfiles de un solo proceso'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeProfileSingleProcessPrivilege'
  ExpectedValue    = @('*S-1-5-32-544')
  ComparisonMethod = 'PrivilegeSet'
}
