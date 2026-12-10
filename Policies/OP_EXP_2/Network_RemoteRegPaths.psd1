###############################################################################
# Network_RemoteRegPaths.psd1
# Acceso a redes: rutas del Registro accesibles remotamente
###############################################################################

@{
  Name             = 'Network_RemoteRegPaths'
  Description      = 'Acceso a redes: rutas del Registro accesibles remotamente'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.2'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Control\SecurePipeServers\winreg\AllowedExactPaths'
  Property         = 'Machine'
  ValueKind        = 'MultiString'
  ExpectedValue    = @('software\microsoft\windows nt\currentversion', 'system\currentcontrolset\control\productoptions', 'system\currentcontrolset\control\server applications')
  ComparisonMethod = 'ExactSet'
}
