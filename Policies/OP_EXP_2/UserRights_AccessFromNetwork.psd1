###############################################################################
# UserRights_AccessFromNetwork.psd1
# Tener acceso a este equipo desde la red
###############################################################################

@{
  Name             = 'UserRights_AccessFromNetwork'
  Description      = 'Tener acceso a este equipo desde la red'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeNetworkLogonRight'
  ExpectedValue    = @('*S-1-5-32-544', '*S-1-5-32-545')
  ComparisonMethod = 'PrivilegeSet'
}
