###############################################################################
# FVE_OSPlatformValidationBIOS_PCR00.psd1
# BitLocker: PCR 0 en el perfil de validación de plataforma del TPM para
# firmware BIOS
###############################################################################

@{
  Name             = 'FVE_OSPlatformValidationBIOS_PCR00'
  Description      = 'BitLocker: PCR 0 en el perfil de validación de plataforma del TPM para firmware BIOS'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS'
  Property         = '0'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
