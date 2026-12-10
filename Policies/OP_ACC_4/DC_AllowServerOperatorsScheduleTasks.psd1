###############################################################################
# DC_AllowServerOperatorsScheduleTasks.psd1
# Controlador de dominio: permitir a los operadores de servidor programar tareas
###############################################################################

@{
  Name             = 'DC_AllowServerOperatorsScheduleTasks'
  Description      = 'Controlador de dominio: permitir a los operadores de servidor programar tareas'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.4'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa'
  Property         = 'SubmitControl'
  ExpectedValue    = 0
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  AppliesTo        = 'DomainController'
}
