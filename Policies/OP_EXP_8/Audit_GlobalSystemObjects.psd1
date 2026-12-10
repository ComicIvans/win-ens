###############################################################################
# Audit_GlobalSystemObjects.psd1
# Auditoría: auditar el acceso de objetos globales del sistema (deshabilitado)
###############################################################################

@{
  Name             = 'Audit_GlobalSystemObjects'
  Description      = 'Auditoría: auditar el acceso de objetos globales del sistema (deshabilitado)'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.8'
  Path             = 'HKLM:\System\CurrentControlSet\Control\Lsa'
  Property         = 'AuditBaseObjects'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
