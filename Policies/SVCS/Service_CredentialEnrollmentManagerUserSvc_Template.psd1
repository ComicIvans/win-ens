###############################################################################
# Service_CredentialEnrollmentManagerUserSvc_Template.psd1
# Plantilla del servicio por usuario: Administrador de inscripción de
# credenciales (CredentialEnrollmentManagerUserSvc)
###############################################################################

@{
  Name               = 'Service_CredentialEnrollmentManagerUserSvc_Template'
  Description        = 'Plantilla del servicio por usuario: Administrador de inscripción de credenciales (CredentialEnrollmentManagerUserSvc)'
  Type               = 'Registry'
  EnsMeasure         = 'op.exp.2'
  RequireExistingKey = $true
  Path               = 'HKLM:\System\CurrentControlSet\Services\CredentialEnrollmentManagerUserSvc'
  Property           = 'Start'
  ValueKind          = 'DWord'
  ExpectedValue      = 3
  ComparisonMethod   = 'AllowedValues'
  AllowedValues      = @(3)
  RequiresRestart    = $true
  Reference          = 'CCN-STIC-599AB25 7.2.2'
  Source             = 'Guía'
}
