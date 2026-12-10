###############################################################################
# FileAcl_ras_WOW64.psd1
# Permisos de la carpeta %SystemRoot%\SysWOW64\ras (datos del Acceso remoto
# RAS)
###############################################################################

@{
  Name             = 'FileAcl_ras_WOW64'
  Description      = 'Permisos de la carpeta %SystemRoot%\SysWOW64\ras (datos del Acceso remoto RAS)'
  Type             = 'FileSecurity'
  EnsMeasure       = 'op.acc.4'
  Mode             = 0
  Path             = '%SystemRoot%\SysWOW64\ras'
  ExpectedValue    = 'D:PAR(A;OICI;0x1200a9;;;AU)(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)'
  ComparisonMethod = 'SecurityDescriptor'
  AccessRisk       = 'SystemFileAcl'
  SetNotice        = 'Se sustituyen los permisos de la carpeta %SystemRoot%\SysWOW64\ras por una lista protegida (sin herencia): control total solo para SYSTEM y Administradores; lectura y ejecución para Usuarios autenticados. TrustedInstaller pierde el acceso, por lo que Windows Update o SFC podrían fallar al actualizar o reparar su contenido.'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
