###############################################################################
# Defender_Sig_UpdateOnStartUp.psd1
# Defender: buscar firmas nuevas al iniciar el equipo
###############################################################################

@{
  Name             = 'Defender_Sig_UpdateOnStartUp'
  Description      = 'Defender: buscar firmas nuevas al iniciar el equipo'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Signature Updates'
  Property         = 'UpdateOnStartUp'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
