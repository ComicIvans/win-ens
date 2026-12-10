###############################################################################
# TestHelpers.ps1
# Shared setup of the Pester tests. Every test file of the module starts with:
#
#   BeforeDiscovery { . (Join-Path $PSScriptRoot 'TestHelpers.ps1'); Import-WinEnsForTest }
#   InModuleScope WinEns {
#     BeforeAll { Reset-WinEnsState }
#     Describe ... { }
#   }
#
# Inside InModuleScope the code runs in the scope of the module: $script:Info,
# $script:Config... are the variables of the module, Mock replaces the commands
# that the module calls, and $PSScriptRoot is not reliable (use Get-WinEnsRoot).
# The code inside InModuleScope does not see the variables of BeforeDiscovery: data
# for -ForEach built there must be passed in, for example
#   InModuleScope WinEns -Parameters @{ Files = $files } { Describe ... -ForEach $Files { } }
# Never assign a module variable that the tests do not own (for example
# $script:RepoRoot): the test files share the module.
###############################################################################

# Imports the module once per PowerShell session. The test files share it: each one resets its state with
# Reset-WinEnsState
function Import-WinEnsForTest {
  if (-not (Get-Module -Name WinEns)) {
    Import-Module (Join-Path $PSScriptRoot '..\Modules\WinEns\WinEns.psd1') -Global -Force -ErrorAction Stop
  }
}
