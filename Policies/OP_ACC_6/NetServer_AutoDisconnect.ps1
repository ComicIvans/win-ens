###############################################################################
# NetServer_AutoDisconnect.ps1
# Servidor de red Microsoft: tiempo de inactividad requerido antes de suspender
# la sesión
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name             = 'NetServer_AutoDisconnect'
  Description      = 'Servidor de red Microsoft: tiempo de inactividad requerido antes de suspender la sesión'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.2'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters'
  Property         = 'AutoDisconnect'
  ExpectedValue    = 15
  ValueKind        = 'DWord'
  ComparisonMethod = 'LessOrEqual'
  # Cota inferior: -1 (0xFFFFFFFF) desactiva la desconexión por inactividad
  MinimumValue     = 0
}
