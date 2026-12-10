###############################################################################
# UserRights_AddWorkstationsToDomain.psd1
# Agregar estaciones de trabajo al dominio
#
# Sustituye a la política del catálogo (Policies) en el perfil ENS_599AB25: el
# paquete no asigna este derecho a nadie; el catálogo compartido lo asigna a
# @('*S-1-5-32-544'). El valor de los perfiles heredados no cambia.
###############################################################################

@{
  Name             = 'UserRights_AddWorkstationsToDomain'
  Description      = 'Agregar estaciones de trabajo al dominio'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeMachineAccountPrivilege'
  ExpectedValue    = @()
  ComparisonMethod = 'PrivilegeSet'
  AppliesTo        = 'DomainController'
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
