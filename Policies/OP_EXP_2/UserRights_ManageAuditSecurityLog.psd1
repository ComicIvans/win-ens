###############################################################################
# UserRights_ManageAuditSecurityLog.psd1
# Administrar registro de seguridad y auditoría
###############################################################################

@{
  Name             = 'UserRights_ManageAuditSecurityLog'
  Description      = 'Administrar registro de seguridad y auditoría'
  Type             = 'Security'
  EnsMeasure       = 'op.exp.8'
  Area             = 'Privilege Rights'
  Property         = 'SeSecurityPrivilege'
  ExpectedValue    = @('*S-1-5-32-544')
  ComparisonMethod = 'PrivilegeSet'
}
