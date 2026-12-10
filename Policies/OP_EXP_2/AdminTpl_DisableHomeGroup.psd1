###############################################################################
# AdminTpl_DisableHomeGroup.psd1
# Grupo Hogar: impedir que el equipo se una a un grupo en el hogar
###############################################################################

@{
  Name             = 'AdminTpl_DisableHomeGroup'
  Description      = 'Grupo Hogar: impedir que el equipo se una a un grupo en el hogar'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.2'
  Path             = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\HomeGroup'
  Property         = 'DisableHomeGroup'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.1.3'
  Source           = 'Guía'
}
