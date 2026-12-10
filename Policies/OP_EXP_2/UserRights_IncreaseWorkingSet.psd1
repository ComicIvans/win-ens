###############################################################################
# UserRights_IncreaseWorkingSet.psd1
# Aumentar el espacio de trabajo de un proceso
###############################################################################

@{
  Name             = 'UserRights_IncreaseWorkingSet'
  Description      = 'Aumentar el espacio de trabajo de un proceso'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeIncreaseWorkingSetPrivilege'
  ExpectedValue    = @('*S-1-5-19', '*S-1-5-20', '*S-1-5-32-544')
  ComparisonMethod = 'PrivilegeSet'
}
