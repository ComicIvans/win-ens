###############################################################################
# FileAcl_UsersPublic.psd1
# Permisos de la carpeta %SystemDrive%\Users\Public (perfil público compartido)
###############################################################################

@{
  Name             = 'FileAcl_UsersPublic'
  Description      = 'Permisos de la carpeta %SystemDrive%\Users\Public (perfil público compartido)'
  Type             = 'FileSecurity'
  EnsMeasure       = 'op.acc.4'
  Mode             = 0
  Path             = '%SystemDrive%\Users\Public'
  ExpectedValue    = 'D:PAR(A;OICI;FA;;;BA)(A;OICI;FA;;;SY)(A;OICI;0x1200a9;;;BU)'
  ComparisonMethod = 'SecurityDescriptor'
  AccessRisk       = 'SystemFileAcl'
  SetNotice        = 'Se sustituyen los permisos de la carpeta %SystemDrive%\Users\Public por una lista protegida (sin herencia): control total solo para Administradores y SYSTEM; lectura y ejecución para Usuarios. Los usuarios estándar ya no podrán escribir en las carpetas públicas. TrustedInstaller pierde el acceso, por lo que Windows Update o SFC podrían fallar al actualizar o reparar su contenido.'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
