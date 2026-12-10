###############################################################################
# EventLog_Sys_MaxSize.psd1
# Sistema: Tamaño máximo del registro
#
# Any size of at least 32768 KB (33554432 bytes) complies, up to the maximum of
# an event log (4194240 KB = 4294901760 bytes). A group policy
# (HKLM\SOFTWARE\Policies\Microsoft\Windows\EventLog\System, MaxSize in KB)
# takes precedence and is reported as a warning.
###############################################################################

@{
  Name             = 'EventLog_Sys_MaxSize'
  Description      = 'Sistema: Tamaño máximo del registro'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.8'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\EventLog\System'
  Property         = 'MaxSize'
  ExpectedValue    = 33554432
  ValueKind        = 'DWord'
  ComparisonMethod = 'GreaterOrEqual'
  MaximumValue     = 4294901760
}
