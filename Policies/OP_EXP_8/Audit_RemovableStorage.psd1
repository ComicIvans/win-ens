###############################################################################
# Audit_RemovableStorage.psd1
# Auditoría: Almacenamiento extraíble
###############################################################################

@{
  Name             = 'Audit_RemovableStorage'
  Description      = 'Auditoría: Almacenamiento extraíble'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE9245-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'SuccessAndFailure'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
