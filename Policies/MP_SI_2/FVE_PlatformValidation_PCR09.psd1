###############################################################################
# FVE_PlatformValidation_PCR09.psd1
# BitLocker: PCR 9 en el perfil de validación de plataforma del TPM (directiva
# heredada de Windows 7)
###############################################################################

@{
  Name             = 'FVE_PlatformValidation_PCR09'
  Description      = 'BitLocker: PCR 9 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7)'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE\PlatformValidation'
  Property         = '9'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
