###############################################################################
# Audit_OtherPolicyChangeEvents.psd1
# Auditoría: Otros eventos de cambio de directiva
###############################################################################

@{
  Name             = 'Audit_OtherPolicyChangeEvents'
  Description      = 'Auditoría: Otros eventos de cambio de directiva'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE9234-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'Failure'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
