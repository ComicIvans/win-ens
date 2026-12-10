###############################################################################
# UAC_AdminApprovalModeBuiltinAdmin.psd1
# Control de cuentas de usuario: Modo de aprobación de administrador para la
# cuenta predefinida Administrador
###############################################################################

@{
  Name             = 'UAC_AdminApprovalModeBuiltinAdmin'
  Description      = 'Control de cuentas de usuario: Modo de aprobación de administrador para la cuenta predefinida Administrador'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.4'
  Path             = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
  Property         = 'FilterAdministratorToken'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
}
