###############################################################################
# Audit_SecuritySystemExtension.psd1
# Auditoría: Extensión del sistema de seguridad
###############################################################################

@{
  Name             = 'Audit_SecuritySystemExtension'
  Description      = 'Auditoría: Extensión del sistema de seguridad'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE9211-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'Success'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
