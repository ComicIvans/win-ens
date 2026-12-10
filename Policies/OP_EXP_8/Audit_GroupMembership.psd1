###############################################################################
# Audit_GroupMembership.psd1
# Auditoría: Pertenencia a grupos
###############################################################################

@{
  Name             = 'Audit_GroupMembership'
  Description      = 'Auditoría: Pertenencia a grupos'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE9247-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'Success'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
