###############################################################################
# Audit_ObjectAccess.psd1
# Auditar el acceso a objetos
###############################################################################

@{
  Name             = 'Audit_ObjectAccess'
  Description      = 'Auditar el acceso a objetos'
  Type             = 'Security'
  EnsMeasure       = 'op.exp.8'
  Area             = 'Event Audit'
  Property         = 'AuditObjectAccess'
  ExpectedValue    = 3
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(3)
}
