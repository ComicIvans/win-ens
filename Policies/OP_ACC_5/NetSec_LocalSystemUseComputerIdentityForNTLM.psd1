###############################################################################
# NetSec_LocalSystemUseComputerIdentityForNTLM.psd1
# Seguridad de red: permitir que LocalSystem use la identidad del equipo para
# NTLM
###############################################################################

@{
  Name             = 'NetSec_LocalSystemUseComputerIdentityForNTLM'
  Description      = 'Seguridad de red: permitir que LocalSystem use la identidad del equipo para NTLM'
  Type             = 'Registry'
  EnsMeasure       = 'mp.com.3'
  Path             = 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa'
  Property         = 'UseMachineId'
  ExpectedValue    = 1
  ValueKind        = 'DWord'
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
}
