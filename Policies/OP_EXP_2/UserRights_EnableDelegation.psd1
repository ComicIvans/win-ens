###############################################################################
# UserRights_EnableDelegation.psd1
# Habilitar confianza con el equipo y las cuentas de usuario para delegación
###############################################################################

@{
  Name             = 'UserRights_EnableDelegation'
  Description      = 'Habilitar confianza con el equipo y las cuentas de usuario para delegación'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeEnableDelegationPrivilege'
  ExpectedValue    = @()
  ComparisonMethod = 'PrivilegeSet'
  AppliesTo        = 'DomainController'
}
