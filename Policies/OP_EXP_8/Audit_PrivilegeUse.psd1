###############################################################################
# Audit_PrivilegeUse.psd1
# Auditar el uso de privilegios
###############################################################################

@{
  Name             = 'Audit_PrivilegeUse'
  Description      = 'Auditar el uso de privilegios'
  Type             = 'Security'
  EnsMeasure       = 'op.exp.8'
  Area             = 'Event Audit'
  Property         = 'AuditPrivilegeUse'
  ExpectedValue    = 3
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(3)
}
