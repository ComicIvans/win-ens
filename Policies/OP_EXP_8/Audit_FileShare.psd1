###############################################################################
# Audit_FileShare.psd1
# Auditoría: Recurso compartido de archivos
###############################################################################

@{
  Name             = 'Audit_FileShare'
  Description      = 'Auditoría: Recurso compartido de archivos'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE9224-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'SuccessAndFailure'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
