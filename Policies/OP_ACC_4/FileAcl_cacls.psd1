###############################################################################
# FileAcl_cacls.psd1
# Permisos del archivo %SystemRoot%\System32\cacls.exe (antigua herramienta de
# edición de permisos)
###############################################################################

@{
  Name             = 'FileAcl_cacls'
  Description      = 'Permisos del archivo %SystemRoot%\System32\cacls.exe (antigua herramienta de edición de permisos)'
  Type             = 'FileSecurity'
  EnsMeasure       = 'op.acc.4'
  Mode             = 0
  Path             = '%SystemRoot%\System32\cacls.exe'
  ExpectedValue    = 'D:PAR(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)'
  ComparisonMethod = 'SecurityDescriptor'
  AccessRisk       = 'SystemFileAcl'
  SetNotice        = 'Se sustituyen los permisos del archivo %SystemRoot%\System32\cacls.exe por una lista protegida (sin herencia): control total solo para SYSTEM y Administradores. Los usuarios sin privilegios de administrador no podrán ejecutarlo ni cargarlo. TrustedInstaller pierde el acceso, por lo que Windows Update o SFC podrían fallar al actualizar o reparar este archivo.'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
