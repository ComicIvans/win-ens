###############################################################################
# UserRights_RemoteShutdown.psd1
# Forzar cierre desde un sistema remoto
###############################################################################

@{
  Name             = 'UserRights_RemoteShutdown'
  Description      = 'Forzar cierre desde un sistema remoto'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeRemoteShutdownPrivilege'
  ExpectedValue    = @('*S-1-5-32-544')
  ComparisonMethod = 'PrivilegeSet'
}
