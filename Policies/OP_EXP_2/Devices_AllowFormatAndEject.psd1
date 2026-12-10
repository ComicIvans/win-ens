###############################################################################
# Devices_AllowFormatAndEject.psd1
# Dispositivos: permitir formatear y expulsar medios extraíbles
#
# AllocateDASD is a REG_SZ (type 1 in sceregvl.inf): '0' administrators,
# '1' administrators and power users, '2' administrators and interactive
# users.
###############################################################################

@{
  Name             = 'Devices_AllowFormatAndEject'
  Description      = 'Dispositivos: permitir formatear y expulsar medios extraíbles'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.2'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
  Property         = 'AllocateDASD'
  ExpectedValue    = '0'
  ValueKind        = 'String'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @('0')
}
