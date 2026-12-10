###############################################################################
# NetClient_SendPlaintextTo3rdPartySMB.psd1
# Cliente de redes de Microsoft: enviar contraseña sin cifrar
# a servidores SMB de terceros
###############################################################################

@{
  Name             = 'NetClient_SendPlaintextTo3rdPartySMB'
  Description      = 'Cliente de redes de Microsoft: enviar contraseña sin cifrar a servidores SMB de terceros'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.2'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters'
  Property         = 'EnablePlainTextPassword'
  ExpectedValue    = 0
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
}
