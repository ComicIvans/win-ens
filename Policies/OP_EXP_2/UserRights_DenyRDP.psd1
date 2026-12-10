###############################################################################
# UserRights_DenyRDP.psd1
# Denegar inicio de sesión a través de Servicios de Escritorio remoto
###############################################################################

@{
  Name             = 'UserRights_DenyRDP'
  Description      = 'Denegar inicio de sesión a través de Servicios de Escritorio remoto'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeDenyRemoteInteractiveLogonRight'
  ExpectedValue    = @('*S-1-1-0')
  ComparisonMethod = 'PrivilegeSet'
  AccessRisk       = 'RemoteDesktop'
}
