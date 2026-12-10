###############################################################################
# FVE_OSPlatformValidationBIOS_PCR15.psd1
# BitLocker: PCR 15 en el perfil de validación de plataforma del TPM para
# firmware BIOS
###############################################################################

@{
  Name             = 'FVE_OSPlatformValidationBIOS_PCR15'
  Description      = 'BitLocker: PCR 15 en el perfil de validación de plataforma del TPM para firmware BIOS'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS'
  Property         = '15'
  ValueKind        = 'DWord'
  ExpectedValue    = 0
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(0)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
