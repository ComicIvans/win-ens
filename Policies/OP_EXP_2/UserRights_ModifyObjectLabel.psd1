###############################################################################
# UserRights_ModifyObjectLabel.psd1
# Modificar la etiqueta de un objeto
###############################################################################

@{
  Name             = 'UserRights_ModifyObjectLabel'
  Description      = 'Modificar la etiqueta de un objeto'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeRelabelPrivilege'
  ExpectedValue    = @()
  ComparisonMethod = 'PrivilegeSet'
}
