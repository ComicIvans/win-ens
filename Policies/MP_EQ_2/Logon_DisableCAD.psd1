###############################################################################
# Logon_DisableCAD.psd1
# Inicio de sesión interactivo: no requerir Ctrl+Alt+Supr
###############################################################################

@{
  Name             = 'Logon_DisableCAD'
  Description      = 'Inicio de sesión interactivo: no requerir Ctrl+Alt+Supr'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.6'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
  Property         = 'DisableCAD'
  ExpectedValue    = 0
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
}
