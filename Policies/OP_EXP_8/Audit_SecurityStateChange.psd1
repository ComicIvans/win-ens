###############################################################################
# Audit_SecurityStateChange.psd1
# Auditoría: Cambio de estado de seguridad
###############################################################################

@{
  Name             = 'Audit_SecurityStateChange'
  Description      = 'Auditoría: Cambio de estado de seguridad'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE9210-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'Success'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
