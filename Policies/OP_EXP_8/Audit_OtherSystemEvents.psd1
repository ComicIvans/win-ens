###############################################################################
# Audit_OtherSystemEvents.psd1
# Auditoría: Otros eventos del sistema
###############################################################################

@{
  Name             = 'Audit_OtherSystemEvents'
  Description      = 'Auditoría: Otros eventos del sistema'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE9214-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'SuccessAndFailure'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
