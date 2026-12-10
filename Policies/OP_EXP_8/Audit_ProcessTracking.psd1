###############################################################################
# Audit_ProcessTracking.psd1
# Auditar el seguimiento de procesos
###############################################################################

@{
  Name             = 'Audit_ProcessTracking'
  Description      = 'Auditar el seguimiento de procesos'
  Type             = 'Security'
  EnsMeasure       = 'op.exp.8'
  Area             = 'Event Audit'
  Property         = 'AuditProcessTracking'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
}
