###############################################################################
# UserRights_Impersonate.psd1
# Suplantar a un cliente tras la autenticación
###############################################################################

@{
  Name             = 'UserRights_Impersonate'
  Description      = 'Suplantar a un cliente tras la autenticación'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeImpersonatePrivilege'
  ExpectedValue    = @('*S-1-5-19', '*S-1-5-20', '*S-1-5-32-544', '*S-1-5-6')
  ComparisonMethod = 'PrivilegeSet'
}
