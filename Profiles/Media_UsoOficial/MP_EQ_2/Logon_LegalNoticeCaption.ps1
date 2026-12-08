###############################################################################
# Logon_LegalNoticeCaption.ps1
# Inicio de sesión interactivo: título del mensaje legal
###############################################################################

# The title can be set in config.json (LegalNoticeCaption). When it is set, the policy requires exactly that title.
# When it is not, any existing title is kept, and the generic title below is only written if there is none
$legalNoticeCaption = "$($Global:Config.LegalNoticeCaption)".Trim()

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name             = 'Logon_LegalNoticeCaption'
  Description      = 'Inicio de sesión interactivo: título del mensaje legal'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.6'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
  Property         = 'legalnoticecaption'
  ExpectedValue    = if ($legalNoticeCaption) { $legalNoticeCaption } else { 'AVISO LEGAL' }
  ValueKind        = 'String'
  ComparisonMethod = if ($legalNoticeCaption) { 'AllowedValues' } else { 'NotEmpty' }
  AllowedValues    = if ($legalNoticeCaption) { @($legalNoticeCaption) } else { $null }
}
