###############################################################################
# UserRights_LogonAsBatch.psd1
# Iniciar sesión como proceso por lotes
###############################################################################

@{
  Name             = 'UserRights_LogonAsBatch'
  Description      = 'Iniciar sesión como proceso por lotes'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeBatchLogonRight'
  ExpectedValue    = @()
  ComparisonMethod = 'PrivilegeSet'
}
