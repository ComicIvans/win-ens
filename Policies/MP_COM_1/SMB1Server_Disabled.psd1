###############################################################################
# SMB1Server_Disabled.psd1
# Servidor SMB: protocolo SMBv1 deshabilitado
###############################################################################

@{
  Name             = 'SMB1Server_Disabled'
  Description      = 'Servidor SMB: protocolo SMBv1 deshabilitado'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.1'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters'
  Property         = 'SMB1'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  RequiresRestart  = $true
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
