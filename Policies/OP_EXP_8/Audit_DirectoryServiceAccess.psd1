###############################################################################
# Audit_DirectoryServiceAccess.psd1
# Auditar el acceso al servicio de directorio
###############################################################################

@{
  Name             = 'Audit_DirectoryServiceAccess'
  Description      = 'Auditar el acceso al servicio de directorio'
  Type             = 'Security'
  EnsMeasure       = 'op.exp.8'
  Area             = 'Event Audit'
  Property         = 'AuditDSAccess'
  ExpectedValue    = 3
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(3)
  AppliesTo        = 'DomainController'
}
