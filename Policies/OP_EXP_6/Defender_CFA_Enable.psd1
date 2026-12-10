###############################################################################
# Defender_CFA_Enable.psd1
# Defender: activar el acceso controlado a carpetas
###############################################################################

@{
  Name             = 'Defender_CFA_Enable'
  Description      = 'Defender: activar el acceso controlado a carpetas'
  Type             = 'Registry'
  EnsMeasure       = 'op.exp.6'
  Path             = 'HKLM:\Software\Policies\Microsoft\Windows Defender\Windows Defender Exploit Guard\Controlled Folder Access'
  Property         = 'EnableControlledFolderAccess'
  ValueKind        = 'DWord'
  ExpectedValue    = 1
  ComparisonMethod = 'AllowedValues'
  AllowedValues    = @(1)
  SetNotice        = 'El acceso controlado a carpetas puede impedir que aplicaciones legítimas escriban en las carpetas protegidas (Documentos, Imágenes, Escritorio...). Si alguna deja de funcionar, añádela como aplicación permitida en Seguridad de Windows.'
  Reference        = 'CCN-STIC-599AB25 7.8.2'
  Source           = 'Guía'
}
