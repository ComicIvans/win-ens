@{
  RootModule           = 'WinEns.psm1'
  ModuleVersion        = '3.0.0'
  GUID                 = '6d0f4f3e-8a0c-4d65-9b8e-2f7c1a9b4e21'
  Author               = 'Iván Salido Cobo'
  Description          = 'Configuración de seguridad de equipos Windows cliente independientes según el ENS y las guías CCN-STIC.'
  PowerShellVersion    = '5.1'
  CompatiblePSEditions = @('Desktop', 'Core')
  FunctionsToExport    = @('Invoke-WinEns', 'Get-WinEnsVersion')
  CmdletsToExport      = @()
  VariablesToExport    = @()
  AliasesToExport      = @()
}
