###############################################################################
# Logon_LegalNoticeCaption.ps1
# Inicio de sesión interactivo: título del mensaje legal
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name             = 'Logon_LegalNoticeCaption'
  Description      = 'Inicio de sesión interactivo: título del mensaje legal'
  Type             = 'Registry'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
  Property         = 'legalnoticecaption'
  ExpectedValue    = 'AVISO LEGAL'
  ValueKind        = 'String'
  ComparisonMethod = 'NotEmpty'
}
