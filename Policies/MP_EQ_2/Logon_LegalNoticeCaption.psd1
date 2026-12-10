###############################################################################
# Logon_LegalNoticeCaption.psd1
# Inicio de sesión interactivo: título del mensaje legal
###############################################################################

# The title can be set in config.json (ConfigValueKey). When it is set, the policy requires exactly that title
# (AllowedValues). When it is not, any existing title is kept (NotEmpty), and the generic title below is only
# written if there is none

@{
  Name             = 'Logon_LegalNoticeCaption'
  Description      = 'Inicio de sesión interactivo: título del mensaje legal'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.6'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
  Property         = 'legalnoticecaption'
  ExpectedValue    = 'AVISO LEGAL'
  ValueKind        = 'String'
  ComparisonMethod = 'NotEmpty'
  AllowedValues    = $null
  ConfigValueKey   = 'LegalNoticeCaption'
}
