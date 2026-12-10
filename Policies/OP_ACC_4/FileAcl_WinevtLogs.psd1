###############################################################################
# FileAcl_WinevtLogs.psd1
# Permisos de la carpeta %SystemRoot%\system32\winevt\Logs (registros de
# eventos)
###############################################################################

@{
  Name             = 'FileAcl_WinevtLogs'
  Description      = 'Permisos de la carpeta %SystemRoot%\system32\winevt\Logs (registros de eventos)'
  Type             = 'FileSecurity'
  EnsMeasure       = 'op.acc.4'
  Mode             = 0
  Path             = '%SystemRoot%\system32\winevt\Logs'
  ExpectedValue    = 'D:PARAI(A;OICI;FA;;;S-1-5-80-880578595-1860270145-482643319-2788375705-1540778122)(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)'
  ComparisonMethod = 'SecurityDescriptor'
  AccessRisk       = 'SystemFileAcl'
  SetNotice        = 'Se sustituyen los permisos de la carpeta %SystemRoot%\system32\winevt\Logs por una lista protegida (sin herencia): control total solo para el servicio EventLog, SYSTEM y Administradores. Los usuarios sin privilegios de administrador perderán el acceso. TrustedInstaller pierde el acceso, por lo que Windows Update o SFC podrían fallar al actualizar o reparar su contenido.'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
