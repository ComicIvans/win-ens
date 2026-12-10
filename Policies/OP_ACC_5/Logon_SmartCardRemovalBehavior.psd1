###############################################################################
# Logon_SmartCardRemovalBehavior.psd1
# Inicio de sesión interactivo: comportamiento de extracción de tarjeta
# inteligente
#
# ScRemoveOption is a REG_SZ (type 1 in sceregvl.inf, as secpol.msc writes
# it): '0' no action, '1' lock workstation, '2' force logoff, '3' disconnect
# if it is a remote session.
###############################################################################

@{
  Name             = 'Logon_SmartCardRemovalBehavior'
  Description      = 'Inicio de sesión interactivo: comportamiento de extracción de tarjeta inteligente'
  Type             = 'Registry'
  EnsMeasure       = 'mp.eq.2'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
  Property         = 'ScRemoveOption'
  ExpectedValue    = '1'
  ValueKind        = 'String'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @('1', '2', '3')
}
