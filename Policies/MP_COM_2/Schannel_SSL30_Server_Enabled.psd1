###############################################################################
# Schannel_SSL30_Server_Enabled.psd1
# SCHANNEL: SSL 3.0 deshabilitado como servidor
###############################################################################

@{
  Name             = 'Schannel_SSL30_Server_Enabled'
  Description      = 'SCHANNEL: SSL 3.0 deshabilitado como servidor'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.2'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\SSL 3.0\Server'
  Property         = 'Enabled'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  RequiresRestart  = $true
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
