###############################################################################
# UAC_UIAccessDesktop.psd1
# Control de cuentas de usuario: permitir que las aplicaciones UIAccess pidan
# confirmación de elevación sin usar el escritorio seguro
###############################################################################

@{
  Name             = 'UAC_UIAccessDesktop'
  Description      = 'Control de cuentas de usuario: permitir que las aplicaciones UIAccess pidan confirmación de elevación sin usar el escritorio seguro'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.4'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
  Property         = 'EnableUIADesktopToggle'
  ExpectedValue    = 0
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
}
