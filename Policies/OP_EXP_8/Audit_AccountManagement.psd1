###############################################################################
# Audit_AccountManagement.psd1
# Auditar la administración de cuentas
###############################################################################

@{
  Name             = 'Audit_AccountManagement'
  Description      = 'Auditar la administración de cuentas'
  Type             = 'Security'
  EnsMeasure       = 'op.exp.8'
  Area             = 'Event Audit'
  Property         = 'AuditAccountManage'
  ExpectedValue    = 3
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(3)
}
