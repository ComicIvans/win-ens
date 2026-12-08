###############################################################################
# Service_PlugPlay.ps1
# Plug and Play (PlugPlay)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_PlugPlay'
  Description   = 'Plug and Play (PlugPlay)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'PlugPlay'
  ExpectedValue = 'Automatic'
}
