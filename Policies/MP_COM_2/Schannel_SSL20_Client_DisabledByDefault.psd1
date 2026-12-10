###############################################################################
# Schannel_SSL20_Client_DisabledByDefault.psd1
# SCHANNEL: SSL 2.0 no se ofrece por defecto como cliente
###############################################################################

@{
  Name             = 'Schannel_SSL20_Client_DisabledByDefault'
  Description      = 'SCHANNEL: SSL 2.0 no se ofrece por defecto como cliente'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.2'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\SSL 2.0\Client'
  Property         = 'DisabledByDefault'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  RequiresRestart  = $true
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
