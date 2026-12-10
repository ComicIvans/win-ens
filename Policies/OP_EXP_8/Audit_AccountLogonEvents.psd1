###############################################################################
# Audit_AccountLogonEvents.psd1
# Auditar eventos de inicio de sesión de cuenta
###############################################################################

@{
  Name             = 'Audit_AccountLogonEvents'
  Description      = 'Auditar eventos de inicio de sesión de cuenta'
  Type             = 'Security'
  EnsMeasure       = 'op.exp.8'
  Area             = 'Event Audit'
  Property         = 'AuditAccountLogon'
  ExpectedValue    = 3
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(3)
}
