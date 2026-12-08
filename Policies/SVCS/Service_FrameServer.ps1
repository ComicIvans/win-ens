###############################################################################
# Service_FrameServer.ps1
# Servicio FrameServer de la Cámara de Windows (FrameServer)
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name          = 'Service_FrameServer'
  Description   = 'Servicio FrameServer de la Cámara de Windows (FrameServer)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.2'
  ServiceName   = 'FrameServer'
  ExpectedValue = 'Automatic'
}
