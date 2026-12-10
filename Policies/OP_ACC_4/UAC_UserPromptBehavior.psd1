###############################################################################
# UAC_UserPromptBehavior.psd1
# Control de cuentas de usuario: comportamiento de la petición de elevación
# para los usuarios estándar
###############################################################################

@{
  Name             = 'UAC_UserPromptBehavior'
  Description      = 'Control de cuentas de usuario: comportamiento de la petición de elevación para los usuarios estándar'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.4'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
  Property         = 'ConsentPromptBehaviorUser'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0, 1)
}
