###############################################################################
# Audit_PolicyChange.psd1
# Auditar el cambio de directivas
###############################################################################

@{
  Name             = 'Audit_PolicyChange'
  Description      = 'Auditar el cambio de directivas'
  Type             = 'Security'
  EnsMeasure       = 'op.exp.8'
  Area             = 'Event Audit'
  Property         = 'AuditPolicyChange'
  ExpectedValue    = 3
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(3)
}
