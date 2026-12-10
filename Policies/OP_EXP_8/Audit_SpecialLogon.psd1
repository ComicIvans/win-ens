###############################################################################
# Audit_SpecialLogon.psd1
# Auditoría: Inicio de sesión especial
###############################################################################

@{
  Name             = 'Audit_SpecialLogon'
  Description      = 'Auditoría: Inicio de sesión especial'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE921B-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'Success'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
