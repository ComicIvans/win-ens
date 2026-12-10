###############################################################################
# UserRights_DenyService.psd1
# Denegar el inicio de sesión como servicio
###############################################################################

@{
  Name             = 'UserRights_DenyService'
  Description      = 'Denegar el inicio de sesión como servicio'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeDenyServiceLogonRight'
  ExpectedValue    = @('*S-1-5-32-546', '*S-1-5-7')
  ComparisonMethod = 'PrivilegeSet'
}
