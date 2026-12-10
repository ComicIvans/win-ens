###############################################################################
# Biometrics_CredentialProviderEnabled.psd1
# Biometría: permitir el inicio de sesión con el proveedor de credenciales
# biométricas
###############################################################################

@{
  Name             = 'Biometrics_CredentialProviderEnabled'
  Description      = 'Biometría: permitir el inicio de sesión con el proveedor de credenciales biométricas'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.6'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\Biometrics\Credential Provider'
  Property         = 'Enabled'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.1.3'
  Source           = 'Guía'
}
