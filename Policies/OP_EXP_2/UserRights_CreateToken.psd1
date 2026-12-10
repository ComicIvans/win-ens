###############################################################################
# UserRights_CreateToken.psd1
# Crear un objeto símbolo (token)
###############################################################################

@{
  Name             = 'UserRights_CreateToken'
  Description      = 'Crear un objeto símbolo (token)'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeCreateTokenPrivilege'
  ExpectedValue    = @()
  ComparisonMethod = 'PrivilegeSet'
}
