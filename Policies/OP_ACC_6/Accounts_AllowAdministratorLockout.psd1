###############################################################################
# Accounts_AllowAdministratorLockout.psd1
# Permitir el bloqueo de la cuenta Administrador integrada
###############################################################################

@{
  Name             = 'Accounts_AllowAdministratorLockout'
  Description      = 'Permitir el bloqueo de la cuenta Administrador integrada'
  Type             = 'Security'
  EnsMeasure       = 'op.acc.6'
  Area             = 'System Access'
  Property         = 'AllowAdministratorLockout'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  SetNotice        = 'La cuenta Administrador integrada también se bloqueará tras los intentos fallidos y, con la duración de bloqueo indefinida del perfil, solo otro administrador podrá desbloquearla. Mantén al menos dos cuentas de administrador habilitadas.'
  Reference        = 'CCN-STIC-599AB25 7.3.3'
  Source           = 'Guía'
}
