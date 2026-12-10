###############################################################################
# Service_SNMPTrap.psd1
# Captura de SNMP (SNMPTrap)
###############################################################################

@{
  Name          = 'Service_SNMPTrap'
  Description   = 'Captura de SNMP (SNMPTrap)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'SNMPTrap'
  ExpectedValue = 'Disabled'
}
