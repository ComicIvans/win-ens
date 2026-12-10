###############################################################################
# Audit_AuthenticationPolicyChange.psd1
# Auditoría: Cambio de directiva de autenticación
###############################################################################

@{
  Name             = 'Audit_AuthenticationPolicyChange'
  Description      = 'Auditoría: Cambio de directiva de autenticación'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE9230-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'Success'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
