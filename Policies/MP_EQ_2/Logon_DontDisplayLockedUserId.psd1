###############################################################################
# Logon_DontDisplayLockedUserId.psd1
# Inicio de sesión interactivo: mostrar información de usuario cuando se bloquee
# la sesión
###############################################################################

@{
  Name             = 'Logon_DontDisplayLockedUserId'
  Description      = 'Inicio de sesión interactivo: mostrar información de usuario cuando se bloquee la sesión'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.6'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
  Property         = 'DontDisplayLockedUserId'
  ExpectedValue    = 3
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(3)
}
