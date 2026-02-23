###############################################################################
# Logon_LegalNoticeText.ps1
# Inicio de sesión interactivo: texto del mensaje legal
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name             = 'Logon_LegalNoticeText'
  Description      = 'Inicio de sesión interactivo: texto del mensaje legal'
  Type             = 'Registry'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
  Property         = 'legalnoticetext'
  ExpectedValue    = 'El acceso a este sistema esta restringido a usuarios autorizados. Todas las actividades pueden ser monitorizadas y auditadas. El uso indebido podra dar lugar a responsabilidades disciplinarias, civiles o penales.'
  ValueKind        = 'String'
  ComparisonMethod = 'NotEmpty'
}
