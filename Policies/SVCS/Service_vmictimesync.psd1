###############################################################################
# Service_vmictimesync.psd1
# Servicio de sincronización de hora de Hyper-V (vmictimesync)
###############################################################################

@{
  Name          = 'Service_vmictimesync'
  Description   = 'Servicio de sincronización de hora de Hyper-V (vmictimesync)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'vmictimesync'
  ExpectedValue = 'Disabled'
  AccessRisk    = 'VirtualMachine'
}
