###############################################################################
# NetServer_ForceLogoff.psd1
# Servidor de red Microsoft: desconectar a los clientes cuando expire el tiempo
# de inicio de sesión
###############################################################################

@{
  Name             = 'NetServer_ForceLogoff'
  Description      = 'Servidor de red Microsoft: desconectar a los clientes cuando expire el tiempo de inicio de sesión'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.4'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters'
  Property         = 'EnableForcedLogOff'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
}
