###############################################################################
# FileAcl_WindowsLogs.psd1
# Permisos de la carpeta %SystemRoot%\Logs (registros de Windows)
###############################################################################

@{
  Name             = 'FileAcl_WindowsLogs'
  Description      = 'Permisos de la carpeta %SystemRoot%\Logs (registros de Windows)'
  Type             = 'FileSecurity'
  EnsMeasure       = 'op.acc.4'
  Mode             = 0
  Path             = '%SystemRoot%\Logs'
  ExpectedValue    = 'D:PARAI(A;CI;FA;;;S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464)(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;OICI;0x1200a9;;;BU)(A;OICIIO;FA;;;CO)(A;OICI;0x1200a9;;;S-1-15-2-1)(A;OICI;0x1200a9;;;S-1-15-2-2)'
  ComparisonMethod = 'SecurityDescriptor'
  AccessRisk       = 'SystemFileAcl'
  SetNotice        = 'Se sustituyen los permisos de la carpeta %SystemRoot%\Logs por una lista protegida (sin herencia): control total solo para TrustedInstaller, SYSTEM y Administradores; lectura y ejecución para Usuarios, TODOS LOS PAQUETES DE APLICACIONES y TODOS LOS PAQUETES DE APLICACIONES RESTRINGIDOS. TrustedInstaller solo conserva acceso a la propia carpeta y a sus subcarpetas, no a los archivos; Windows Update o SFC podrían fallar al mantener su contenido.'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
