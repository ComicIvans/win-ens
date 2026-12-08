###############################################################################
# Pwd_MaximumPasswordAge.ps1
# Vigencia máxima de la contraseña
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name             = 'Pwd_MaximumPasswordAge'
  Description      = 'Vigencia máxima de la contraseña'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.6'
  Area             = 'System Access'
  Property         = 'MaximumPasswordAge'
  ExpectedValue    = 60
  ComparisonMethod = 'LessOrEqual'
  # Cota inferior: 0 o -1 hacen que la contraseña no caduque nunca
  MinimumValue     = 1
}
