###############################################################################
# Logon_DontDisplayLastUserName.psd1
# Inicio de sesión interactivo: no mostrar el último nombre de usuario
###############################################################################

@{
  Name             = 'Logon_DontDisplayLastUserName'
  Description      = 'Inicio de sesión interactivo: no mostrar el último nombre de usuario'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.6'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
  Property         = 'DontDisplayLastUserName'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
}
