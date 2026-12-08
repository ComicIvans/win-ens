###############################################################################
# UserRights_AddWorkstationsToDomain.ps1
# Agregar estaciones de trabajo al dominio
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name             = 'UserRights_AddWorkstationsToDomain'
  Description      = 'Agregar estaciones de trabajo al dominio'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeMachineAccountPrivilege'
  ExpectedValue    = @('*S-1-5-32-544')
  ComparisonMethod = 'PrivilegeSet'
}
