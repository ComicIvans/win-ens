###############################################################################
# UserRights_DenyLocalLogon.psd1
# Denegar el inicio de sesión local
###############################################################################

@{
  Name             = 'UserRights_DenyLocalLogon'
  Description      = 'Denegar el inicio de sesión local'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeDenyInteractiveLogonRight'
  ExpectedValue    = @('*S-1-5-32-546', '*S-1-5-7')
  ComparisonMethod = 'PrivilegeSet'
}
