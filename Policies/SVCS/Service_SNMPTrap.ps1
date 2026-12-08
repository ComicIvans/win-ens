###############################################################################
# Service_SNMPTrap.ps1
# Captura de SNMP (SNMPTrap)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_SNMPTrap'
  Description   = 'Captura de SNMP (SNMPTrap)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'SNMPTrap'
  ExpectedValue = 'Disabled'
}
