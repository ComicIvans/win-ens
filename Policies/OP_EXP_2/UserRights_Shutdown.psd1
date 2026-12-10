###############################################################################
# UserRights_Shutdown.psd1
# Apagar el sistema
###############################################################################

@{
  Name             = 'UserRights_Shutdown'
  Description      = 'Apagar el sistema'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeShutdownPrivilege'
  ExpectedValue    = @('*S-1-5-32-544', '*S-1-5-32-545')
  ComparisonMethod = 'PrivilegeSet'
}
