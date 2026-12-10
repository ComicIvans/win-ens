###############################################################################
# Audit_OtherObjectAccessEvents.psd1
# Auditoría: Otros eventos de acceso a objetos
###############################################################################

@{
  Name             = 'Audit_OtherObjectAccessEvents'
  Description      = 'Auditoría: Otros eventos de acceso a objetos'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE9227-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'SuccessAndFailure'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
