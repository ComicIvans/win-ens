###############################################################################
# FileAcl_xblGameSave.psd1
# Permisos del archivo %SystemRoot%\system32\xblGameSave.dll (partidas
# guardadas de Xbox Live)
###############################################################################

@{
  Name             = 'FileAcl_xblGameSave'
  Description      = 'Permisos del archivo %SystemRoot%\system32\xblGameSave.dll (partidas guardadas de Xbox Live)'
  Type             = 'FileSecurity'
  EnsMeasure       = 'op.acc.4'
  Mode             = 0
  Path             = '%SystemRoot%\system32\xblGameSave.dll'
  ExpectedValue    = 'D:PAR(A;OICI;FA;;;BA)'
  ComparisonMethod = 'SecurityDescriptor'
  AccessRisk       = 'SystemFileAcl'
  SetNotice        = 'Se sustituyen los permisos del archivo %SystemRoot%\system32\xblGameSave.dll por una lista protegida (sin herencia): control total solo para Administradores. Los usuarios sin privilegios de administrador no podrán ejecutarlo ni cargarlo. TrustedInstaller pierde el acceso, por lo que Windows Update o SFC podrían fallar al actualizar o reparar este archivo.'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
