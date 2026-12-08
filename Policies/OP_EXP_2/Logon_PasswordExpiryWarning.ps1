###############################################################################
# Logon_PasswordExpiryWarning.ps1
# Inicio de sesión interactivo: pedir al usuario que cambie la contraseña
# antes de que expire
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name             = 'Logon_PasswordExpiryWarning'
  Description      = 'Inicio de sesión interactivo: pedir al usuario que cambie la contraseña antes de que expire'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.6'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
  Property         = 'PasswordExpiryWarning'
  ExpectedValue    = 10
  ValueKind        = 'DWord'
  ComparisonMethod = 'LessOrEqual'
  # Cota inferior: 0 desactiva el aviso de caducidad de la contraseña
  MinimumValue     = 1
}
