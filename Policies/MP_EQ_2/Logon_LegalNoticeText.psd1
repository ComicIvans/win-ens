###############################################################################
# Logon_LegalNoticeText.psd1
# Inicio de sesión interactivo: texto del mensaje legal
###############################################################################

# The text can be set in config.json (ConfigValueKey). When it is set, the policy requires exactly that text
# (AllowedValues) and SetNotice is not shown. When it is not, any existing text is kept (NotEmpty), and the generic
# text below is only written if there is none

@{
  Name             = 'Logon_LegalNoticeText'
  Description      = 'Inicio de sesión interactivo: texto del mensaje legal'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.6'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
  Property         = 'legalnoticetext'
  ExpectedValue    = 'El acceso a este sistema está restringido a usuarios autorizados y su uso está sujeto a la política de uso de los medios tecnológicos de la organización. La actividad puede registrarse y auditarse con fines de seguridad, conforme a la información sobre protección de datos facilitada por la organización. El uso indebido podrá dar lugar a responsabilidades disciplinarias, civiles o penales.'
  ValueKind        = 'String'
  ComparisonMethod = 'NotEmpty'
  AllowedValues    = $null
  SetNotice        = 'Se escribirá un texto genérico. Indica en config.json (LegalNoticeText) un texto que identifique a la organización y remita a su política de uso y a su información sobre protección de datos.'
  ConfigValueKey   = 'LegalNoticeText'
}
