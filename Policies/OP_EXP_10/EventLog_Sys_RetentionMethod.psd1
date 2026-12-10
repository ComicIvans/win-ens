###############################################################################
# EventLog_Sys_RetentionMethod.psd1
# Sistema: Método de retención del registro
###############################################################################

@{
  Name             = 'EventLog_Sys_RetentionMethod'
  Description      = 'Sistema: Método de retención del registro'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.8'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\EventLog\System'
  Property         = 'Retention'
  ExpectedValue    = 0
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
}
