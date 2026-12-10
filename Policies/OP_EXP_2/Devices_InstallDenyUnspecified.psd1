###############################################################################
# Devices_InstallDenyUnspecified.psd1
# Instalación de dispositivos: impedir la instalación de dispositivos no
# descritos por otras directivas
###############################################################################

@{
  Name             = 'Devices_InstallDenyUnspecified'
  Description      = 'Instalación de dispositivos: impedir la instalación de dispositivos no descritos por otras directivas'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions'
  Property         = 'DenyUnspecified'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  SetNotice        = 'Solo se podrán instalar los dispositivos de la lista de permitidos (los de Escritorio remoto). Un usuario estándar no podrá instalar periféricos nuevos (memorias USB, impresoras, cámaras...); un administrador sí podrá, porque la directiva AllowAdminInstall le deja saltarse la restricción. Los dispositivos ya instalados siguen funcionando.'
  Reference        = 'CCN-STIC-599AB25 7.5.2'
  Source           = 'Guía'
}
