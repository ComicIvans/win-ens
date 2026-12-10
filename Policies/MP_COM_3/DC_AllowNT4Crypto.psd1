###############################################################################
# DC_AllowNT4Crypto.psd1
# Netlogon (controlador de dominio): no admitir algoritmos criptográficos
# compatibles con Windows NT 4.0
###############################################################################

@{
  Name             = 'DC_AllowNT4Crypto'
  Description      = 'Netlogon (controlador de dominio): no admitir algoritmos criptográficos compatibles con Windows NT 4.0'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.3'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\Netlogon\Parameters'
  Property         = 'AllowNT4Crypto'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  AppliesTo        = 'DomainController'
  Reference        = 'CCN-STIC-599AB25 7.1.3'
  Source           = 'Guía'
}
