###############################################################################
# FileAcl_UsersDefault.psd1
# Permisos de la carpeta %SystemDrive%\Users\Default (perfil de usuario
# predeterminado)
###############################################################################

@{
  Name             = 'FileAcl_UsersDefault'
  Description      = 'Permisos de la carpeta %SystemDrive%\Users\Default (perfil de usuario predeterminado)'
  Type             = 'FileSecurity'
  EnsMeasure       = 'op.acc.4'
  Mode             = 0
  Path             = '%SystemDrive%\Users\Default'
  ExpectedValue    = 'D:PAR(A;OICI;FA;;;BA)(A;OICI;FA;;;SY)(A;OICI;0x1200a9;;;BU)'
  ComparisonMethod = 'SecurityDescriptor'
  AccessRisk       = 'SystemFileAcl'
  SetNotice        = 'Se sustituyen los permisos de la carpeta %SystemDrive%\Users\Default por una lista protegida (sin herencia): control total solo para Administradores y SYSTEM; lectura y ejecución para Usuarios. Los usuarios estándar solo podrán leer el perfil predeterminado. TrustedInstaller pierde el acceso, por lo que Windows Update o SFC podrían fallar al actualizar o reparar su contenido.'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
