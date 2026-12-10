###############################################################################
# UserRights_DelegateSessionUserImpersonate.psd1
# Obtener un token de suplantación para otro usuario en la misma sesión
###############################################################################

@{
  Name             = 'UserRights_DelegateSessionUserImpersonate'
  Description      = 'Obtener un token de suplantación para otro usuario en la misma sesión'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeDelegateSessionUserImpersonatePrivilege'
  ExpectedValue    = @('*S-1-5-32-544')
  ComparisonMethod = 'PrivilegeSet'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
