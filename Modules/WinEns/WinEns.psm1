###############################################################################
# WinEns.psm1
# Module of the tool. Main.ps1 imports it and calls Invoke-WinEns
###############################################################################

Set-StrictMode -Version Latest

# Folder of the module and root folder of the tool
$script:ModuleRoot = $PSScriptRoot
$script:RepoRoot = Split-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -Parent

# Private functions first, then the public ones. $PSScriptRoot is not used inside the loop, because dot-sourcing a file
# changes it
$moduleFiles = foreach ($folder in @('Private', 'Public')) {
  $folderPath = Join-Path $script:ModuleRoot $folder
  if (Test-Path -LiteralPath $folderPath) {
    Get-ChildItem -LiteralPath $folderPath -Filter '*.ps1' -File | Sort-Object Name
  }
}
foreach ($moduleFile in @($moduleFiles)) {
  . $moduleFile.FullName
}
Remove-Variable -Name moduleFiles, moduleFile, folder, folderPath -ErrorAction SilentlyContinue

Reset-WinEnsState

Export-ModuleMember -Function @('Invoke-WinEns', 'Get-WinEnsVersion')
