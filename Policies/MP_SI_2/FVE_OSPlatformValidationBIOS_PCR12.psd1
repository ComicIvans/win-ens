###############################################################################
# FVE_OSPlatformValidationBIOS_PCR12.psd1
# BitLocker: PCR 12 en el perfil de validación de plataforma del TPM para
# firmware BIOS
###############################################################################

@{
  Name             = 'FVE_OSPlatformValidationBIOS_PCR12'
  Description      = 'BitLocker: PCR 12 en el perfil de validación de plataforma del TPM para firmware BIOS'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS'
  Property         = '12'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
