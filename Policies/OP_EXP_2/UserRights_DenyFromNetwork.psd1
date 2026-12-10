###############################################################################
# UserRights_DenyFromNetwork.psd1
# Denegar el acceso a este equipo desde la red
###############################################################################

@{
  Name             = 'UserRights_DenyFromNetwork'
  Description      = 'Denegar el acceso a este equipo desde la red'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeDenyNetworkLogonRight'
  ExpectedValue    = @('*S-1-5-32-546', '*S-1-5-7')
  ComparisonMethod = 'PrivilegeSet'
}
