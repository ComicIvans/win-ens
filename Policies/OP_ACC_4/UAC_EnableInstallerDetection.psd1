###############################################################################
# UAC_EnableInstallerDetection.psd1
# Control de cuentas de usuario: detectar instalaciones de aplicaciones y pedir
# confirmación de elevación
###############################################################################

@{
  Name             = 'UAC_EnableInstallerDetection'
  Description      = 'Control de cuentas de usuario: detectar instalaciones de aplicaciones y pedir confirmación de elevación'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.4'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
  Property         = 'EnableInstallerDetection'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
}
