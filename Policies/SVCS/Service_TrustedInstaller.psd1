###############################################################################
# Service_TrustedInstaller.psd1
# Instalador de módulos de Windows (TrustedInstaller)
###############################################################################

@{
  Name          = 'Service_TrustedInstaller'
  Description   = 'Instalador de módulos de Windows (TrustedInstaller)'
  Type          = 'Service'
  EnsMeasure    = 'op.exp.4'
  ServiceName   = 'TrustedInstaller'
  ExpectedValue = 'Manual'
}
