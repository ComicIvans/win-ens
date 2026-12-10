###############################################################################
# Audit_SystemEvents.psd1
# Auditar eventos del sistema
###############################################################################

@{
  Name             = 'Audit_SystemEvents'
  Description      = 'Auditar eventos del sistema'
  Type             = 'Security'
  EnsMeasure       = 'op.exp.8'
  Area             = 'Event Audit'
  Property         = 'AuditSystemEvents'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1, 3)
}
