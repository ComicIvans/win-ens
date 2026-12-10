###############################################################################
# WU_ManagePreviewBuilds.psd1
# Windows Update: control de las compilaciones preliminares (Insider)
###############################################################################

@{
  Name             = 'WU_ManagePreviewBuilds'
  Description      = 'Windows Update: control de las compilaciones preliminares (Insider)'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.4'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows\Windowsupdate'
  Property         = 'ManagePreviewBuildsPolicyValue'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.7.2'
  Source           = 'Guía'
}
