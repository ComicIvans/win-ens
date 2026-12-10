###############################################################################
# tests/PSScriptAnalyzerSettings.psd1
# Rules of PSScriptAnalyzer for the Pester tests: the same as for the tool
# (see ..\PSScriptAnalyzerSettings.psd1), plus two that do not fit tests.
# Run with: Invoke-ScriptAnalyzer -Path .\tests -Recurse -Settings .\tests\PSScriptAnalyzerSettings.psd1
###############################################################################
@{
  Severity     = @('Error', 'Warning', 'Information')
  ExcludeRules = @(
    # Same exclusions as the tool
    'PSUseDeclaredVarsMoreThanAssignments'
    'PSAvoidUsingWriteHost'
    'PSUseSingularNouns'
    'PSUseShouldProcessForStateChangingFunctions'
    # Mocks of the tool's functions declare their parameters, so that calls bind as in the real function, but ignore
    # them
    'PSReviewUnusedParameter'
    # Some tests replace Write-Host to keep the output of the engine out of the test results
    'PSAvoidOverwritingBuiltInCmdlets'
  )
}
