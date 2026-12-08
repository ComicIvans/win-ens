###############################################################################
# UserRights_LockPages.ps1
# Bloquear páginas en la memoria
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name             = 'UserRights_LockPages'
  Description      = 'Bloquear páginas en la memoria'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeLockMemoryPrivilege'
  ExpectedValue    = @()
  ComparisonMethod = 'PrivilegeSet'
}
