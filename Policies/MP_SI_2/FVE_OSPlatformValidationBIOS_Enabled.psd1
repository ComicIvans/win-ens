###############################################################################
# FVE_OSPlatformValidationBIOS_Enabled.psd1
# BitLocker: activar el perfil de validación de plataforma del TPM para
# firmware BIOS
###############################################################################

@{
  Name             = 'FVE_OSPlatformValidationBIOS_Enabled'
  Description      = 'BitLocker: activar el perfil de validación de plataforma del TPM para firmware BIOS'
  Type             = 'Registry'
  EnsMeasure       = 'mp.si.2'
  Path             = 'HKLM:\Software\Policies\Microsoft\FVE\OSPlatformValidation_BIOS'
  Property         = 'Enabled'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  Reference        = 'CCN-STIC-599AB25 7.6.2'
  Source           = 'Guía'
}
