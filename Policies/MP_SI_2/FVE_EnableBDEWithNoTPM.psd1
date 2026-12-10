###############################################################################
# FVE_EnableBDEWithNoTPM.psd1
# BitLocker: permitir BitLocker sin un TPM compatible
###############################################################################

@{
  Name             = 'FVE_EnableBDEWithNoTPM'
  Description      = 'BitLocker: permitir BitLocker sin un TPM compatible'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE'
  Property         = 'EnableBDEWithNoTPM'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  SetNotice        = 'Esta directiva está pensada para equipos sin TPM: permite cifrar la unidad del sistema con contraseña o llave USB de inicio. La política BitLocker_OSVolume de esta herramienta sigue exigiendo un protector TPM con PIN.'
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
