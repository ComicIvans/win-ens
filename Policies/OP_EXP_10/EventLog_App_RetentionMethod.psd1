###############################################################################
# EventLog_App_RetentionMethod.psd1
# Aplicación: Método de retención del registro
###############################################################################

@{
  Name             = 'EventLog_App_RetentionMethod'
  Description      = 'Aplicación: Método de retención del registro'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.8'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\EventLog\Application'
  Property         = 'Retention'
  ExpectedValue    = 0
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
}
