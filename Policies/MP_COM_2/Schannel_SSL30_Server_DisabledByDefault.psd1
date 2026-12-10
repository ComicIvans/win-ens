###############################################################################
# Schannel_SSL30_Server_DisabledByDefault.psd1
# SCHANNEL: SSL 3.0 no se ofrece por defecto como servidor
###############################################################################

@{
  Name             = 'Schannel_SSL30_Server_DisabledByDefault'
  Description      = 'SCHANNEL: SSL 3.0 no se ofrece por defecto como servidor'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.2'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\SSL 3.0\Server'
  Property         = 'DisabledByDefault'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  RequiresRestart  = $true
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
