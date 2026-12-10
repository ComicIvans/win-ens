###############################################################################
# OptionalFeatures_Minimal.psd1
# Características opcionales de Windows: solo las de la lista de la guía
###############################################################################

# The package spells the feature 'MSRDC-Infraestructure'; the list uses the real name 'MSRDC-Infrastructure'.
# MicrosoftWindowsPowerShellV2Root and MicrosoftWindowsPowerShellV2 are kept, as the guide does; a PolicyExceptions
# Value (list of feature names) replaces the whole list

@{
  Name             = 'OptionalFeatures_Minimal'
  Description      = 'Características opcionales de Windows: solo las de la lista de la guía'
  Type             = 'WindowsComponent'
  EnsMeasure       = 'op.exp.2'
  Kind             = 'OptionalFeature'
  ExpectedValue    = @('Client-DeviceLockdown', 'Client-KeyboardFilter', 'Client-UnifiedWriteFilter', 'Windows-Defender-ApplicationGuard', 'WorkFolders-Client', 'SmbDirect', 'MSRDC-Infrastructure', 'SearchEngine-Client-Package', 'Windows-Defender-Default-Definitions', 'Printing-PrintToPDFServices-Features', 'MicrosoftWindowsPowerShellV2Root', 'MicrosoftWindowsPowerShellV2', 'NetFx4-AdvSrvs', 'Internet-Explorer-Optional-amd64')
  ComparisonMethod = 'KeepOnly'
  AccessRisk       = 'IrreversibleRemoval'
  RequiresRestart  = $true
  SetNotice        = 'Se deshabilitarán todas las características opcionales de Windows que no estén en la lista (el cambio requiere reiniciar). La herramienta no puede volver a habilitarlas. Como la guía, la lista conserva Windows PowerShell 2.0, aunque PowerShell 2.0 permite eludir el registro de bloques de script: para quitarlo de la lista, o para conservar otras características, declara en PolicyExceptions un Value con la lista que sustituye a esta.'
  Reference        = 'CCN-STIC-599AB25 7.1.3'
  Source           = 'Guía'
}
