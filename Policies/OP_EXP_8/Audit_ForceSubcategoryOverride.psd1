###############################################################################
# Audit_ForceSubcategoryOverride.psd1
# Auditoría: la configuración de auditoría por subcategorías prevalece sobre la
# de categorías heredada
###############################################################################

@{
  Name             = 'Audit_ForceSubcategoryOverride'
  Description      = 'Auditoría: la configuración de auditoría por subcategorías prevalece sobre la de categorías heredada'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.8'
  Path             = 'HKLM:\System\CurrentControlSet\Control\Lsa'
  Property         = 'SCENoApplyLegacyAuditPolicy'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
