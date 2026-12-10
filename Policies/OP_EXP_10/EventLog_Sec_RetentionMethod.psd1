###############################################################################
# EventLog_Sec_RetentionMethod.psd1
# Seguridad: Método de retención del registro
###############################################################################

@{
  Name             = 'EventLog_Sec_RetentionMethod'
  Description      = 'Seguridad: Método de retención del registro'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.8'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\EventLog\Security'
  Property         = 'Retention'
  ExpectedValue    = 0
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
}
