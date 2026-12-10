###############################################################################
# UserRights_CreatePagefile.psd1
# Crear un archivo de paginación
###############################################################################

@{
  Name             = 'UserRights_CreatePagefile'
  Description      = 'Crear un archivo de paginación'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeCreatePagefilePrivilege'
  ExpectedValue    = @('*S-1-5-32-544')
  ComparisonMethod = 'PrivilegeSet'
}
