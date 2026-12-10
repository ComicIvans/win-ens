###############################################################################
# PowerShell_ModuleLogging.psd1
# PowerShell: activar el registro de módulos
###############################################################################

# The modules whose execution is logged are listed by PowerShell_ModuleLoggingNames (event 4103).

@{
  Name             = 'PowerShell_ModuleLogging'
  Description      = 'PowerShell: activar el registro de módulos'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.8'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ModuleLogging'
  Property         = 'EnableModuleLogging'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'Microsoft: about_Group_Policy_Settings (Turn on Module Logging)'
  Source           = 'Extensión'
}
