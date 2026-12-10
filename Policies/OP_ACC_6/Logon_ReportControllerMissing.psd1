###############################################################################
# Logon_ReportControllerMissing.psd1
# Inicio de sesión: avisar si no se pudo contactar con el servidor de inicio de
# sesión (credenciales en caché)
###############################################################################

@{
  Name             = 'Logon_ReportControllerMissing'
  Description      = 'Inicio de sesión: avisar si no se pudo contactar con el servidor de inicio de sesión (credenciales en caché)'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.6'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
  Property         = 'ReportControllerMissing'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  AppliesTo        = 'DomainMember'
  Reference        = 'CCN-STIC-599AB25 7.1.3'
  Source           = 'Guía'
}
