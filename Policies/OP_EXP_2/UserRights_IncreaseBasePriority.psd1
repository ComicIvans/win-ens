###############################################################################
# UserRights_IncreaseBasePriority.psd1
# Aumentar prioridad de programación
###############################################################################

@{
  Name             = 'UserRights_IncreaseBasePriority'
  Description      = 'Aumentar prioridad de programación'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeIncreaseBasePriorityPrivilege'
  ExpectedValue    = @('*S-1-5-32-544')
  ComparisonMethod = 'PrivilegeSet'
}
