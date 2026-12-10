###############################################################################
# UserRights_DenyBatch.psd1
# Denegar el inicio de sesión como trabajo por lotes
###############################################################################

@{
  Name             = 'UserRights_DenyBatch'
  Description      = 'Denegar el inicio de sesión como trabajo por lotes'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeDenyBatchLogonRight'
  ExpectedValue    = @('*S-1-5-32-546', '*S-1-5-7')
  ComparisonMethod = 'PrivilegeSet'
}
