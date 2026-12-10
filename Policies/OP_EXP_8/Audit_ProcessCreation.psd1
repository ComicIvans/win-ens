###############################################################################
# Audit_ProcessCreation.psd1
# Auditoría: Creación de procesos
###############################################################################

@{
  Name             = 'Audit_ProcessCreation'
  Description      = 'Auditoría: Creación de procesos'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE922B-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'Success'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
