###############################################################################
# DomainMember_MaximumMachineAccountPwdAge.psd1
# Miembro de dominio: duración máxima de contraseña de cuenta de equipo
###############################################################################

@{
  Name             = 'DomainMember_MaximumMachineAccountPwdAge'
  Description      = 'Miembro de dominio: duración máxima de contraseña de cuenta de equipo'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.2'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Services\Netlogon\Parameters'
  Property         = 'MaximumPasswordAge'
  ExpectedValue    = 30
  ValueKind        = 'DWord'
  ComparisonMethod = 'LessOrEqual'
  MinimumValue     = 1
  AppliesTo        = 'DomainMember'
}
