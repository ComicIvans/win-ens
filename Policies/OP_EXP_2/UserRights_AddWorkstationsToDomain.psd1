###############################################################################
# UserRights_AddWorkstationsToDomain.psd1
# Agregar estaciones de trabajo al dominio
#
# Valor de las plantillas de USO OFICIAL de la CCN-STIC-599AB23 (solo los
# administradores). El perfil Media_Estandar lo sustituye por su propio archivo,
# porque su plantilla no asigna este derecho a nadie: los dos valores son correctos.
###############################################################################

@{
  Name             = 'UserRights_AddWorkstationsToDomain'
  Description      = 'Agregar estaciones de trabajo al dominio'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeMachineAccountPrivilege'
  ExpectedValue    = @('*S-1-5-32-544')
  ComparisonMethod = 'PrivilegeSet'
  AppliesTo        = 'DomainController'
}
