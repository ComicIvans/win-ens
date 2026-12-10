###############################################################################
# Audit_DetailedFileShare.psd1
# Auditoría: Recurso compartido de archivos detallado
###############################################################################

@{
  Name             = 'Audit_DetailedFileShare'
  Description      = 'Auditoría: Recurso compartido de archivos detallado'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE9244-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'Failure'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
