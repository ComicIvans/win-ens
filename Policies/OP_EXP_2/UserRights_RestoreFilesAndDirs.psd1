###############################################################################
# UserRights_RestoreFilesAndDirs.psd1
# Restaurar archivos y directorios
###############################################################################

@{
  Name             = 'UserRights_RestoreFilesAndDirs'
  Description      = 'Restaurar archivos y directorios'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'Privilege Rights'
  Property         = 'SeRestorePrivilege'
  ExpectedValue    = @('*S-1-5-32-544', '*S-1-5-32-551')
  ComparisonMethod = 'PrivilegeSet'
}
