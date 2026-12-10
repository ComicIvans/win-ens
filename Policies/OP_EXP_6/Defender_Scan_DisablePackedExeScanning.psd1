###############################################################################
# Defender_Scan_DisablePackedExeScanning.psd1
# Defender: analizar ejecutables empaquetados
###############################################################################

@{
  Name             = 'Defender_Scan_DisablePackedExeScanning'
  Description      = 'Defender: analizar ejecutables empaquetados'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Scan'
  Property         = 'DisablePackedExeScanning'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
