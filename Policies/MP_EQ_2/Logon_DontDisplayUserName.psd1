###############################################################################
# Logon_DontDisplayUserName.psd1
# Inicio de sesión interactivo: no mostrar el nombre de usuario al iniciar
# sesión
###############################################################################

@{
  Name             = 'Logon_DontDisplayUserName'
  Description      = 'Inicio de sesión interactivo: no mostrar el nombre de usuario al iniciar sesión'
  Type             = 'Registry'
  EnsMeasure       = 'op.acc.6'
  Path             = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Policies\System'
  Property         = 'DontDisplayUserName'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.2.2'
  Source           = 'Guía'
}
