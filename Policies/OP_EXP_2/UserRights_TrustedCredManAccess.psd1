###############################################################################
# UserRights_TrustedCredManAccess.psd1
# Obtener acceso al administrador de credenciales como un llamador de confianza
###############################################################################

@{
  Name             = 'UserRights_TrustedCredManAccess'
  Description      = 'Obtener acceso al administrador de credenciales como un llamador de confianza'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeTrustedCredManAccessPrivilege'
  ExpectedValue    = @()
  ComparisonMethod = 'PrivilegeSet'
}
