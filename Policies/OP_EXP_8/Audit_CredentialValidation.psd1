###############################################################################
# Audit_CredentialValidation.psd1
# Auditoría: Validación de credenciales
###############################################################################

@{
  Name             = 'Audit_CredentialValidation'
  Description      = 'Auditoría: Validación de credenciales'
  Type             = 'AuditSubcategory'
  EnsMeasure       = 'op.exp.8'
  SubcategoryGuid  = '{0CCE923F-69AE-11D9-BED3-505054503030}'
  ExpectedValue    = 'SuccessAndFailure'
  ComparisonMethod = 'AuditSetting'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
