###############################################################################
# EventLog_App_RestrictGuest.ps1
# Aplicación: Evitar que el grupo de invitados locales tenga acceso al registro
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name             = 'EventLog_App_RestrictGuest'
  Description      = 'Aplicación: Evitar que el grupo de invitados locales tenga acceso al registro'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.8'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\EventLog\Application'
  Property         = 'RestrictGuestAccess'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
}
