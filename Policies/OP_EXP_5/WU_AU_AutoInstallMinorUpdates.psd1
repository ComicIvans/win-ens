###############################################################################
# WU_AU_AutoInstallMinorUpdates.psd1
# Windows Update: instalar de inmediato las actualizaciones menores
###############################################################################

@{
  Name             = 'WU_AU_AutoInstallMinorUpdates'
  Description      = 'Windows Update: instalar de inmediato las actualizaciones menores'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.4'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\Windowsupdate\AU'
  Property         = 'AutoInstallMinorUpdates'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.7.2'
  Source           = 'Guía'
}
