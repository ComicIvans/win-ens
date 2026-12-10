###############################################################################
# UserRights_GenerateSecurityAudits.psd1
# Generar auditorías de seguridad
###############################################################################

@{
  Name             = 'UserRights_GenerateSecurityAudits'
  Description      = 'Generar auditorías de seguridad'
  Type             = 'Security'
  EnsMeasure       = 'op.exp.8'
  Area             = 'Privilege Rights'
  Property         = 'SeAuditPrivilege'
  ExpectedValue    = @('*S-1-5-19', '*S-1-5-20')
  ComparisonMethod = 'PrivilegeSet'
}
