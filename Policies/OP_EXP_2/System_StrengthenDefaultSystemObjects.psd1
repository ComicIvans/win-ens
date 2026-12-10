###############################################################################
# System_StrengthenDefaultSystemObjects.psd1
# Objetos de sistema: reforzar los permisos predeterminados de los objetos
# internos del sistema (por ejemplo, vínculos simbólicos)
###############################################################################

@{
  Name             = 'System_StrengthenDefaultSystemObjects'
  Description      = 'Objetos de sistema: reforzar los permisos predeterminados de los objetos internos del sistema (por ejemplo, vínculos simbólicos)'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.2'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager'
  Property         = 'ProtectionMode'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
}
