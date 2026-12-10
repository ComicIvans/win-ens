###############################################################################
# FileAcl_Registration.psd1
# Permisos de la carpeta %SystemRoot%\Registration (catálogo de registro de
# componentes COM+)
###############################################################################

@{
  Name             = 'FileAcl_Registration'
  Description      = 'Permisos de la carpeta %SystemRoot%\Registration (catálogo de registro de componentes COM+)'
  Type             = 'FileSecurity'
  EnsMeasure       = 'op.acc.4'
  Mode             = 0
  Path             = '%SystemRoot%\Registration'
  ExpectedValue    = 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;OICI;0x1200a9;;;BU)'
  ComparisonMethod = 'SecurityDescriptor'
  AccessRisk       = 'SystemFileAcl'
  SetNotice        = 'Se sustituyen los permisos de la carpeta %SystemRoot%\Registration por una lista protegida (sin herencia): control total solo para SYSTEM y Administradores; lectura y ejecución para Usuarios. TrustedInstaller pierde el acceso, por lo que Windows Update o SFC podrían fallar al actualizar o reparar su contenido.'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
