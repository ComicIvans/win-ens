###############################################################################
# Audit_LogonEvents.psd1
# Auditar eventos de inicio de sesión
###############################################################################

@{
  Name             = 'Audit_LogonEvents'
  Description      = 'Auditar eventos de inicio de sesión'
  Type             = 'Security'
  EnsMeasure       = 'op.exp.8'
  Area             = 'Event Audit'
  Property         = 'AuditLogonEvents'
  ExpectedValue    = 3
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(3)
}
