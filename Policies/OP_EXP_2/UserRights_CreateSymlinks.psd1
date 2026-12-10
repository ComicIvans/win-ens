###############################################################################
# UserRights_CreateSymlinks.psd1
# Crear vínculos simbólicos
###############################################################################

@{
  Name             = 'UserRights_CreateSymlinks'
  Description      = 'Crear vínculos simbólicos'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeCreateSymbolicLinkPrivilege'
  ExpectedValue    = @('*S-1-5-32-544')
  ComparisonMethod = 'PrivilegeSet'
}
