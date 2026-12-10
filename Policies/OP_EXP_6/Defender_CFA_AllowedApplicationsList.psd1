###############################################################################
# Defender_CFA_AllowedApplicationsList.psd1
# Defender: usar la lista propia de aplicaciones permitidas del acceso
# controlado a carpetas
###############################################################################

@{
  Name             = 'Defender_CFA_AllowedApplicationsList'
  Description      = 'Defender: usar la lista propia de aplicaciones permitidas del acceso controlado a carpetas'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Windows Defender Exploit Guard\Controlled Folder Access'
  Property         = 'ExploitGuard_ControlledFolderAccess_AllowedApplications'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
