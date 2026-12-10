###############################################################################
# Defender_Scan_DisableHeuristics.psd1
# Defender: mantener activa la detección heurística
###############################################################################

@{
  Name             = 'Defender_Scan_DisableHeuristics'
  Description      = 'Defender: mantener activa la detección heurística'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Scan'
  Property         = 'DisableHeuristics'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
