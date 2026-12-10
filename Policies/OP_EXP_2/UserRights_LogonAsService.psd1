###############################################################################
# UserRights_LogonAsService.psd1
# Iniciar sesión como servicio
###############################################################################

@{
  Name             = 'UserRights_LogonAsService'
  Description      = 'Iniciar sesión como servicio'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeServiceLogonRight'
  ExpectedValue    = @()
  ComparisonMethod = 'PrivilegeSet'
}
