###############################################################################
# UserRights_AddWorkstationsToDomain.ps1
# Agregar estaciones de trabajo al dominio
#
# Sustituye a la política del catálogo (Policies) en este perfil: la plantilla
# MEDIA - Estándar de la CCN-STIC-599AB23 no asigna este derecho a nadie, mientras
# que las de USO OFICIAL lo asignan solo a los administradores.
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
  ExpectedValue    = @()
  ComparisonMethod = 'PrivilegeSet'
}
