###############################################################################
# AccountLockoutThreshold.psd1
# Umbral de bloqueo de cuenta
###############################################################################

@{
  Name             = 'AccountLockoutThreshold'
  Description      = 'Umbral de bloqueo de cuenta'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.6'
  Area             = 'System Access'
  Property         = 'LockoutBadCount'
  ExpectedValue    = 5
  ComparisonMethod = 'LessOrEqual'
  MinimumValue     = 1
}
