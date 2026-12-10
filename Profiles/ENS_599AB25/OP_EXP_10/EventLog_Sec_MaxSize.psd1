###############################################################################
# EventLog_Sec_MaxSize.psd1
# Seguridad: Tamaño máximo del registro
#
# Sustituye a la política del catálogo (Policies) en el perfil ENS_599AB25: el
# paquete fija 16384 KB (16777216 bytes) como mínimo; el catálogo compartido
# exige 167772160 bytes. El valor de los perfiles heredados no cambia.
###############################################################################

@{
  Name             = 'EventLog_Sec_MaxSize'
  Description      = 'Seguridad: Tamaño máximo del registro'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.8'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\EventLog\Security'
  Property         = 'MaxSize'
  ExpectedValue    = 16777216
  ValueKind        = 'DWord'
  ComparisonMethod = 'GreaterOrEqual'
  MaximumValue     = 4294901760
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
