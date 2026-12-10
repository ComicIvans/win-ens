###############################################################################
# UserRights_TakeOwnership.psd1
# Tomar posesión de archivos y otros objetos
###############################################################################

@{
  Name             = 'UserRights_TakeOwnership'
  Description      = 'Tomar posesión de archivos y otros objetos'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeTakeOwnershipPrivilege'
  ExpectedValue    = @('*S-1-5-32-544')
  ComparisonMethod = 'PrivilegeSet'
}
