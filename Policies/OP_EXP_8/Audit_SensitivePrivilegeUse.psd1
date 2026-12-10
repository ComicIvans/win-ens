###############################################################################
# Audit_SensitivePrivilegeUse.psd1
# Auditoría: Uso de privilegios confidenciales
###############################################################################

@{
  Name             = 'Audit_SensitivePrivilegeUse'
  Description      = 'Auditoría: Uso de privilegios confidenciales'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE9228-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'Success'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
