###############################################################################
# Audit_OtherLogonLogoffEvents.psd1
# Auditoría: Otros eventos de inicio y cierre de sesión
###############################################################################

@{
  Name             = 'Audit_OtherLogonLogoffEvents'
  Description      = 'Auditoría: Otros eventos de inicio y cierre de sesión'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE921C-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'SuccessAndFailure'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
