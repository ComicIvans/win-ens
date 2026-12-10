###############################################################################
# FileAcl_PhoneCallHistoryApis.psd1
# Permisos del archivo %SystemRoot%\System32\PhoneCallHistoryApis.dll (API del
# historial de llamadas)
###############################################################################

@{
  Name             = 'FileAcl_PhoneCallHistoryApis'
  Description      = 'Permisos del archivo %SystemRoot%\System32\PhoneCallHistoryApis.dll (API del historial de llamadas)'
  Type             = 'FileSecurity'
  EnsMeasure       = 'op.acc.4'
  Mode             = 0
  Path             = '%SystemRoot%\System32\PhoneCallHistoryApis.dll'
  ExpectedValue    = 'D:PAR(A;OICI;FA;;;BA)'
  ComparisonMethod = 'SecurityDescriptor'
  AccessRisk       = 'SystemFileAcl'
  SetNotice        = 'Se sustituyen los permisos del archivo %SystemRoot%\System32\PhoneCallHistoryApis.dll por una lista protegida (sin herencia): control total solo para Administradores. Los usuarios sin privilegios de administrador no podrán ejecutarlo ni cargarlo. TrustedInstaller pierde el acceso, por lo que Windows Update o SFC podrían fallar al actualizar o reparar este archivo.'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
