###############################################################################
# FVE_PlatformValidation_PCR10.psd1
# BitLocker: PCR 10 en el perfil de validación de plataforma del TPM (directiva
# heredada de Windows 7)
###############################################################################

@{
  Name             = 'FVE_PlatformValidation_PCR10'
  Description      = 'BitLocker: PCR 10 en el perfil de validación de plataforma del TPM (directiva heredada de Windows 7)'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE\PlatformValidation'
  Property         = '10'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
