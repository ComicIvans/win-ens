###############################################################################
# FileAcl_runonce_WOW64.psd1
# Permisos del archivo %SystemRoot%\SysWOW64\runonce.exe (ejecución de tareas
# RunOnce)
###############################################################################

@{
  Name             = 'FileAcl_runonce_WOW64'
  Description      = 'Permisos del archivo %SystemRoot%\SysWOW64\runonce.exe (ejecución de tareas RunOnce)'
  Type             = 'FileSecurity'
  EnsMeasure       = 'op.acc.4'
  Mode             = 0
  Path             = '%SystemRoot%\SysWOW64\runonce.exe'
  ExpectedValue    = 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)'
  ComparisonMethod = 'SecurityDescriptor'
  AccessRisk       = 'SystemFileAcl'
  SetNotice        = 'Se sustituyen los permisos del archivo %SystemRoot%\SysWOW64\runonce.exe por una lista protegida (sin herencia): control total solo para SYSTEM y Administradores. Los usuarios sin privilegios de administrador no podrán ejecutarlo ni cargarlo. TrustedInstaller pierde el acceso, por lo que Windows Update o SFC podrían fallar al actualizar o reparar este archivo.'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
