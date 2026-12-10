###############################################################################
# Logon_DisableAutomaticRestartSignOn.psd1
# Inicio de sesión: no iniciar sesión automáticamente con el último usuario
# tras un reinicio del sistema
###############################################################################

@{
  Name             = 'Logon_DisableAutomaticRestartSignOn'
  Description      = 'Inicio de sesión: no iniciar sesión automáticamente con el último usuario tras un reinicio del sistema'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.6'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
  Property         = 'DisableAutomaticRestartSignOn'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.1.3'
  Source           = 'Guía'
}
