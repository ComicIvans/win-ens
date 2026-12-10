###############################################################################
# Schannel_TLS10_Client_DisabledByDefault.psd1
# SCHANNEL: TLS 1.0 no se ofrece por defecto como cliente
###############################################################################

@{
  Name             = 'Schannel_TLS10_Client_DisabledByDefault'
  Description      = 'SCHANNEL: TLS 1.0 no se ofrece por defecto como cliente'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.2'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\TLS 1.0\Client'
  Property         = 'DisabledByDefault'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  RequiresRestart  = $true
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
