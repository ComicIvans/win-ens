###############################################################################
# System_OptionalSubsystems.psd1
# Configuración del sistema: subsistemas opcionales
###############################################################################

@{
  Name             = 'System_OptionalSubsystems'
  Description      = 'Configuración del sistema: subsistemas opcionales'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.2'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\SubSystems'
  Property         = 'Optional'
  ExpectedValue    = @()
  ValueKind        = 'MultiString'
  ComparisonMethod = 'ExactSet'
}
