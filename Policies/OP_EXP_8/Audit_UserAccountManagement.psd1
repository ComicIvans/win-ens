###############################################################################
# Audit_UserAccountManagement.psd1
# Auditoría: Administración de cuentas de usuario
###############################################################################

@{
  Name             = 'Audit_UserAccountManagement'
  Description      = 'Auditoría: Administración de cuentas de usuario'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE9235-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'SuccessAndFailure'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
