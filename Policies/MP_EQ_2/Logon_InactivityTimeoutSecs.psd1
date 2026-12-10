###############################################################################
# Logon_InactivityTimeoutSecs.psd1
# Inicio de sesión interactivo: límite de inactividad del equipo
###############################################################################

@{
  Name             = 'Logon_InactivityTimeoutSecs'
  Description      = 'Inicio de sesión interactivo: límite de inactividad del equipo'
  Type             = 'Registry'
  EnsMeasure       = 'mp.eq.2'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
  Property         = 'InactivityTimeoutSecs'
  ExpectedValue    = 600
  ValueKind        = 'DWord'
  ComparisonMethod = 'LessOrEqual'
  MinimumValue     = 1
}
