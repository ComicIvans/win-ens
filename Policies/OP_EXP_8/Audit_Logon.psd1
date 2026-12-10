###############################################################################
# Audit_Logon.psd1
# Auditoría: Inicio de sesión
###############################################################################

@{
  Name             = 'Audit_Logon'
  Description      = 'Auditoría: Inicio de sesión'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE9215-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'SuccessAndFailure'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
