###############################################################################
# UserRights_ProfileSystemPerformance.psd1
# Generar perfiles de rendimiento del sistema
###############################################################################

@{
  Name             = 'UserRights_ProfileSystemPerformance'
  Description      = 'Generar perfiles de rendimiento del sistema'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeSystemProfilePrivilege'
  ExpectedValue    = @('*S-1-5-32-544')
  ComparisonMethod = 'PrivilegeSet'
}
