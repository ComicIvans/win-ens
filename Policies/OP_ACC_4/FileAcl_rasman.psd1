###############################################################################
# FileAcl_rasman.psd1
# Permisos del archivo %SystemRoot%\System32\rasman.dll (componente del Acceso
# remoto RAS)
###############################################################################

@{
  Name             = 'FileAcl_rasman'
  Description      = 'Permisos del archivo %SystemRoot%\System32\rasman.dll (componente del Acceso remoto RAS)'
  Type             = 'FileSecurity'
  EnsMeasure       = 'op.acc.4'
  Mode             = 0
  Path             = '%SystemRoot%\System32\rasman.dll'
  ExpectedValue    = 'D:PAR(A;OICI;0x1200a9;;;AU)(A;OICI;FA;;;BA)'
  ComparisonMethod = 'SecurityDescriptor'
  AccessRisk       = 'SystemFileAcl'
  SetNotice        = 'Se sustituyen los permisos del archivo %SystemRoot%\System32\rasman.dll por una lista protegida (sin herencia): control total solo para Administradores; lectura y ejecución para Usuarios autenticados. TrustedInstaller pierde el acceso, por lo que Windows Update o SFC podrían fallar al actualizar o reparar este archivo.'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
