###############################################################################
# Network_ForceLogoffWhenLogonHoursExpire.psd1
# Seguridad de red: forzar el cierre de sesión cuando expire la hora de inicio
# de sesión
###############################################################################

@{
  Name             = 'Network_ForceLogoffWhenLogonHoursExpire'
  Description      = 'Seguridad de red: forzar el cierre de sesión cuando expire la hora de inicio de sesión'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.4'
  Area             = 'System Access'
  Property         = 'ForceLogoffWhenHourExpire'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
}
