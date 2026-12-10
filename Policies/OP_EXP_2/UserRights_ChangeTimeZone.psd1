###############################################################################
# UserRights_ChangeTimeZone.psd1
# Cambiar la zona horaria
###############################################################################

@{
  Name             = 'UserRights_ChangeTimeZone'
  Description      = 'Cambiar la zona horaria'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeTimeZonePrivilege'
  ExpectedValue    = @('*S-1-5-19', '*S-1-5-32-544')
  ComparisonMethod = 'PrivilegeSet'
}
