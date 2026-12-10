###############################################################################
# UserRights_CreateGlobal.psd1
# Crear objetos globales
###############################################################################

@{
  Name             = 'UserRights_CreateGlobal'
  Description      = 'Crear objetos globales'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeCreateGlobalPrivilege'
  ExpectedValue    = @('*S-1-5-19', '*S-1-5-20', '*S-1-5-32-544', '*S-1-5-6')
  ComparisonMethod = 'PrivilegeSet'
}
