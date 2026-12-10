###############################################################################
# UserRights_ActAsPartOfOS.psd1
# Actuar como parte del sistema operativo
###############################################################################

@{
  Name             = 'UserRights_ActAsPartOfOS'
  Description      = 'Actuar como parte del sistema operativo'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeTcbPrivilege'
  ExpectedValue    = @()
  ComparisonMethod = 'PrivilegeSet'
}
