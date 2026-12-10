###############################################################################
# EventLog_Sec_MaxSize.psd1
# Seguridad: Tamaño máximo del registro
#
# The tool follows CLARA, which expects 163840 KB (167772160 bytes), and not the
# CCN templates ([Event Log] Security MaximumLogSize = 16384 KB in the
# Estándar template, line 27, and in the UO template, line 28). Any larger size
# complies, up to the maximum of an event log (4194240 KB = 4294901760 bytes).
# A group policy (HKLM\SOFTWARE\Policies\Microsoft\Windows\EventLog\Security,
# MaxSize in KB) takes precedence and is reported as a warning.
###############################################################################

@{
  Name             = 'EventLog_Sec_MaxSize'
  Description      = 'Seguridad: Tamaño máximo del registro'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.8'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\EventLog\Security'
  Property         = 'MaxSize'
  ExpectedValue    = 167772160
  ValueKind        = 'DWord'
  ComparisonMethod = 'GreaterOrEqual'
  MaximumValue     = 4294901760
}
