###############################################################################
# UserRights_SyncDirectoryServiceData.psd1
# Sincronizar los datos del servicio de directorio
###############################################################################

@{
  Name             = 'UserRights_SyncDirectoryServiceData'
  Description      = 'Sincronizar los datos del servicio de directorio'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeSyncAgentPrivilege'
  ExpectedValue    = @()
  ComparisonMethod = 'PrivilegeSet'
  AppliesTo        = 'DomainController'
}
