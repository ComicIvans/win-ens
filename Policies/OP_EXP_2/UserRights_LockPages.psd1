###############################################################################
# UserRights_LockPages.psd1
# Bloquear páginas en la memoria
###############################################################################

@{
  Name             = 'UserRights_LockPages'
  Description      = 'Bloquear páginas en la memoria'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeLockMemoryPrivilege'
  ExpectedValue    = @()
  ComparisonMethod = 'PrivilegeSet'
}
