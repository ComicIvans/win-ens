###############################################################################
# UserRights_AssignPrimaryToken.psd1
# Reemplazar un símbolo (token) de nivel de proceso
###############################################################################

@{
  Name             = 'UserRights_AssignPrimaryToken'
  Description      = 'Reemplazar un símbolo (token) de nivel de proceso'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeAssignPrimaryTokenPrivilege'
  ExpectedValue    = @('*S-1-5-19', '*S-1-5-20')
  ComparisonMethod = 'PrivilegeSet'
}
