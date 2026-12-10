###############################################################################
# EventLog_Sys_RestrictGuest.psd1
# Sistema: Evitar que el grupo de invitados locales tenga acceso al registro
###############################################################################

@{
  Name             = 'EventLog_Sys_RestrictGuest'
  Description      = 'Sistema: Evitar que el grupo de invitados locales tenga acceso al registro'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.8'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\EventLog\System'
  Property         = 'RestrictGuestAccess'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
}
