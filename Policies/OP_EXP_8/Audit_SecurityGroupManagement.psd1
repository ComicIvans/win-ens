###############################################################################
# Audit_SecurityGroupManagement.psd1
# Auditoría: Administración de grupos de seguridad
###############################################################################

@{
  Name             = 'Audit_SecurityGroupManagement'
  Description      = 'Auditoría: Administración de grupos de seguridad'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE9237-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'Success'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
