###############################################################################
# FileAcl_WindowsSecurity.psd1
# Permisos de la carpeta %SystemRoot%\security (base de datos y plantillas de
# seguridad)
###############################################################################

@{
  Name             = 'FileAcl_WindowsSecurity'
  Description      = 'Permisos de la carpeta %SystemRoot%\security (base de datos y plantillas de seguridad)'
  Type             = 'FileSecurity'
  EnsMeasure       = 'op.acc.4'
  Mode             = 0
  Path             = '%SystemRoot%\security'
  ExpectedValue    = 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)'
  ComparisonMethod = 'SecurityDescriptor'
  AccessRisk       = 'SystemFileAcl'
  SetNotice        = 'Se sustituyen los permisos de la carpeta %SystemRoot%\security por una lista protegida (sin herencia): control total solo para SYSTEM y Administradores. Los usuarios sin privilegios de administrador perderán el acceso. TrustedInstaller pierde el acceso, por lo que Windows Update o SFC podrían fallar al actualizar o reparar su contenido.'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
