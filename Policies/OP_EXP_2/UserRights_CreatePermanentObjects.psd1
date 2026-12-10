###############################################################################
# UserRights_CreatePermanentObjects.psd1
# Crear objetos compartidos permanentes
###############################################################################

@{
  Name             = 'UserRights_CreatePermanentObjects'
  Description      = 'Crear objetos compartidos permanentes'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeCreatePermanentPrivilege'
  ExpectedValue    = @()
  ComparisonMethod = 'PrivilegeSet'
}
