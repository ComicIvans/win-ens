###############################################################################
# Audit_AccountLockout.psd1
# Auditoría: Bloqueo de cuentas
###############################################################################

@{
  Name             = 'Audit_AccountLockout'
  Description      = 'Auditoría: Bloqueo de cuentas'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE9217-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'Failure'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
