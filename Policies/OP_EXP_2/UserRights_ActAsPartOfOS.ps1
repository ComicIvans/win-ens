###############################################################################
# UserRights_ActAsPartOfOS.ps1
# Actuar como parte del sistema operativo
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name             = 'UserRights_ActAsPartOfOS'
  Description      = 'Actuar como parte del sistema operativo'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeTcbPrivilege'
  ExpectedValue    = @()
  ComparisonMethod = 'PrivilegeSet'
}
