###############################################################################
# Devices_RestrictFloppy.psd1
# Dispositivos: restringir el acceso a disquetes sólo al usuario con sesión
# iniciada localmente
###############################################################################

@{
  Name             = 'Devices_RestrictFloppy'
  Description      = 'Dispositivos: restringir el acceso a disquetes sólo al usuario con sesión iniciada localmente'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.2'
  Path             = 'HKLM:\Software\Microsoft\Windows NT\CurrentVersion\Winlogon'
  Property         = 'AllocateFloppies'
  ExpectedValue    = '1'
  ValueKind        = 'String'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @('1')
}
