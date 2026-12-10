###############################################################################
# Logon_RequireDCAuthToUnlock.psd1
# Inicio de sesión interactivo: requerir la autenticación del controlador de
# dominio para desbloquear la estación de trabajo
###############################################################################

@{
  Name             = 'Logon_RequireDCAuthToUnlock'
  Description      = 'Inicio de sesión interactivo: requerir la autenticación del controlador de dominio para desbloquear la estación de trabajo'
  Type             = 'Registry'
  EnsMeasure       = 'mp.eq.2'
  Path             = 'HKLM:\Software\Microsoft\Windows NT\CurrentVersion\Winlogon'
  Property         = 'ForceUnlockLogon'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  AppliesTo        = 'DomainMember'
}
