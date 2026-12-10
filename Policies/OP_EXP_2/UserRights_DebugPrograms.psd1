###############################################################################
# UserRights_DebugPrograms.psd1
# Depurar programas
###############################################################################

@{
  Name             = 'UserRights_DebugPrograms'
  Description      = 'Depurar programas'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeDebugPrivilege'
  ExpectedValue    = @()
  ComparisonMethod = 'PrivilegeSet'
}
