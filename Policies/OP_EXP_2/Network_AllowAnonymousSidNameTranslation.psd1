###############################################################################
# Network_AllowAnonymousSidNameTranslation.psd1
# Acceso de red: permitir traducción SID/nombre anónima
###############################################################################

@{
  Name             = 'Network_AllowAnonymousSidNameTranslation'
  Description      = 'Acceso de red: permitir traducción SID/nombre anónima'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.2'
  Area             = 'System Access'
  Property         = 'LSAAnonymousNameLookup'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
}
