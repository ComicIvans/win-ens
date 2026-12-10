###############################################################################
# Audit_PlugAndPlayEvents.psd1
# Auditoría: Actividad PNP
###############################################################################

@{
  Name             = 'Audit_PlugAndPlayEvents'
  Description      = 'Auditoría: Actividad PNP'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE9248-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'Success'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
