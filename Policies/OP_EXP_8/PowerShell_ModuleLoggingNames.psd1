###############################################################################
# PowerShell_ModuleLoggingNames.psd1
# PowerShell: registrar la ejecución de todos los módulos
###############################################################################

# The group policy stores each module name as a value of the key ModuleNames whose name and data are the module
# name: '*' = '*' logs every module.

@{
  Name             = 'PowerShell_ModuleLoggingNames'
  Description      = 'PowerShell: registrar la ejecución de todos los módulos'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.8'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ModuleLogging\ModuleNames'
  Property         = '*'
  ValueKind        = 'String'
  ExpectedValue    = '*'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @('*')
  SetNotice        = 'Se registrarán en el registro de eventos los comandos de todos los módulos de PowerShell con los valores de sus parámetros (evento 4103): no pases contraseñas ni otros secretos como texto en la línea de comandos.'
  Reference        = 'Microsoft: about_Group_Policy_Settings (Turn on Module Logging)'
  Source           = 'Extensión'
}
