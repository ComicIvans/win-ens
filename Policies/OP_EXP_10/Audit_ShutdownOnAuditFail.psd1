###############################################################################
# Audit_ShutdownOnAuditFail.psd1
# Auditoría: apagar el sistema de inmediato si no se pueden registrar las
# auditorías de seguridad
###############################################################################

@{
  Name             = 'Audit_ShutdownOnAuditFail'
  Description      = 'Auditoría: apagar el sistema de inmediato si no se pueden registrar las auditorías de seguridad'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.8'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa'
  Property         = 'CrashOnAuditFail'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
}
