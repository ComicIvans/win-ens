###############################################################################
# UserRights_IncreaseQuota.psd1
# Ajustar las cuotas de memoria para un proceso
###############################################################################

@{
  Name             = 'UserRights_IncreaseQuota'
  Description      = 'Ajustar las cuotas de memoria para un proceso'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeIncreaseQuotaPrivilege'
  ExpectedValue    = @('*S-1-5-19', '*S-1-5-20', '*S-1-5-32-544')
  ComparisonMethod = 'PrivilegeSet'
}
