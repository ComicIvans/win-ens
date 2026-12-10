###############################################################################
# UserRights_ManageVolume.psd1
# Realizar tareas de mantenimiento del volumen
###############################################################################

@{
  Name             = 'UserRights_ManageVolume'
  Description      = 'Realizar tareas de mantenimiento del volumen'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeManageVolumePrivilege'
  ExpectedValue    = @('*S-1-5-32-544')
  ComparisonMethod = 'PrivilegeSet'
}
