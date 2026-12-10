###############################################################################
# Devices_AllowInstanceIDs_1.psd1
# Instalación de dispositivos: entrada n.º 1 de la lista de instancias
# permitidas (valor de relleno, un espacio)
###############################################################################

@{
  Name             = 'Devices_AllowInstanceIDs_1'
  Description      = 'Instalación de dispositivos: entrada n.º 1 de la lista de instancias permitidas (valor de relleno, un espacio)'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\DeviceInstall\Restrictions\AllowInstanceIDs'
  Property         = '1'
  ValueKind        = 'String'
  ExpectedValue    = ' '
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(' ')
  Reference        = 'CCN-STIC-599AB25 7.5.2'
  Source           = 'Guía'
}
