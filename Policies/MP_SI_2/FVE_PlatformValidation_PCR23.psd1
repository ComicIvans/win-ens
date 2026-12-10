###############################################################################
# FVE_PlatformValidation_PCR23.psd1
# BitLocker: PCR 23 en el perfil de validación de plataforma del TPM (directiva
# heredada de Windows 7)
###############################################################################

@{
  Name             = 'FVE_PlatformValidation_PCR23'
  Description      = 'BitLocker: PCR 23 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7)'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE\PlatformValidation'
  Property         = '23'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
