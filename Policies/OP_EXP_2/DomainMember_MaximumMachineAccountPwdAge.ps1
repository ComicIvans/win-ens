###############################################################################
# DomainMember_MaximumMachineAccountPwdAge.ps1
# Miembro de dominio: duración máxima de contraseña de cuenta de equipo
###############################################################################

# Object with policy's metadata
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
$PolicyMeta = [PSCustomObject]@{
  Name             = 'DomainMember_MaximumMachineAccountPwdAge'
  Description      = 'Miembro de dominio: duración máxima de contraseña de cuenta de equipo'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.2'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\Netlogon\Parameters'
  Property         = 'MaximumPasswordAge'
  ExpectedValue    = 30
  ValueKind        = 'DWord'
  ComparisonMethod = 'LessOrEqual'
  # Cota inferior: los valores menores que 1 no garantizan la renovación periódica de la contraseña
  MinimumValue     = 1
}
