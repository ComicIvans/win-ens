###############################################################################
# Logon_LegalNoticeText.ps1
# Inicio de sesión interactivo: texto del mensaje legal
###############################################################################

# The text can be set in config.json (LegalNoticeText). When it is set, the policy requires exactly that text. When it
# is not, any existing text is kept, and the generic text below is only written if there is none
$legalNoticeText = "$($Global:Config.LegalNoticeText)".Trim()

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name             = 'Logon_LegalNoticeText'
  Description      = 'Inicio de sesión interactivo: texto del mensaje legal'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.6'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
  Property         = 'legalnoticetext'
  ExpectedValue    = if ($legalNoticeText) { $legalNoticeText } else { 'El acceso a este sistema está restringido a usuarios autorizados y su uso está sujeto a la política de uso de los medios tecnológicos de la organización. La actividad puede registrarse y auditarse con fines de seguridad, conforme a la información sobre protección de datos facilitada por la organización. El uso indebido podrá dar lugar a responsabilidades disciplinarias, civiles o penales.' }
  ValueKind        = 'String'
  ComparisonMethod = if ($legalNoticeText) { 'AllowedValues' } else { 'NotEmpty' }
  AllowedValues    = if ($legalNoticeText) { @($legalNoticeText) } else { $null }
  SetNotice        = if ($legalNoticeText) { $null } else { 'Se escribirá un texto genérico. Indica en config.json (LegalNoticeText) un texto que identifique a la organización y remita a su política de uso y a su información sobre protección de datos.' }
}
