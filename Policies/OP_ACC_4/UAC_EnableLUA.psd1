###############################################################################
# UAC_EnableLUA.psd1
# Control de cuentas de usuario: ejecutar todos los administradores en Modo de
# aprobación de administrador
###############################################################################

@{
  Name             = 'UAC_EnableLUA'
  Description      = 'Control de cuentas de usuario: ejecutar todos los administradores en Modo de aprobación de administrador'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.4'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
  Property         = 'EnableLUA'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
}
