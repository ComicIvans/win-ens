###############################################################################
# Audit_MPSSVCRuleLevelPolicyChange.psd1
# Auditoría: Cambio de directiva de nivel de reglas MPSSVC
###############################################################################

@{
  Name             = 'Audit_MPSSVCRuleLevelPolicyChange'
  Description      = 'Auditoría: Cambio de directiva de nivel de reglas MPSSVC'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE9232-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'SuccessAndFailure'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
