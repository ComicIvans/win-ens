###############################################################################
# Audit_AuditPolicyChange.psd1
# Auditoría: Cambio de directiva de auditoría
###############################################################################

@{
  Name             = 'Audit_AuditPolicyChange'
  Description      = 'Auditoría: Cambio de directiva de auditoría'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE922F-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'Success'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
