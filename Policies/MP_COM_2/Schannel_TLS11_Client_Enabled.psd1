###############################################################################
# Schannel_TLS11_Client_Enabled.psd1
# SCHANNEL: TLS 1.1 deshabilitado como cliente
###############################################################################

@{
  Name             = 'Schannel_TLS11_Client_Enabled'
  Description      = 'SCHANNEL: TLS 1.1 deshabilitado como cliente'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.2'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\TLS 1.1\Client'
  Property         = 'Enabled'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  RequiresRestart  = $true
  SetNotice        = 'Se deshabilitará TLS 1.1 como cliente. Las aplicaciones, servicios o equipos antiguos que solo admitan TLS 1.1 dejarán de poder establecer conexiones cifradas con este equipo.'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
