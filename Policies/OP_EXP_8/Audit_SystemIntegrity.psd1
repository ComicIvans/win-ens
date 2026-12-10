###############################################################################
# Audit_SystemIntegrity.psd1
# Auditoría: Integridad del sistema
###############################################################################

@{
  Name             = 'Audit_SystemIntegrity'
  Description      = 'Auditoría: Integridad del sistema'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE9212-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'SuccessAndFailure'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
