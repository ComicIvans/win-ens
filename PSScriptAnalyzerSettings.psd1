###############################################################################
# PSScriptAnalyzerSettings.psd1
# Rules of PSScriptAnalyzer (1.25.0 or later) for the tool, its policies and
# its maintenance scripts (the tests use tests\PSScriptAnalyzerSettings.psd1).
# The CI workflow fails on any finding. Run with:
#   'Main.ps1', 'Modules', 'Policies', 'Profiles', 'tools' | ForEach-Object { Invoke-ScriptAnalyzer -Path $_ -Recurse -Settings .\PSScriptAnalyzerSettings.psd1 }
###############################################################################
@{
  Severity     = @('Error', 'Warning', 'Information')
  ExcludeRules = @(
    # The engine shares its state (configuration, execution information, metadata of groups and policies) through
    # global variables. Replacing them is part of turning the tool into a real module, which is pending
    'PSAvoidGlobalVars'
    # Policy files assign $PolicyMeta, which the engine reads after loading them with dot sourcing
    'PSUseDeclaredVarsMoreThanAssignments'
    # Interactive console tool: Write-Host shows coloured messages, menus and tables, and does not pollute the output
    # of the functions that return values
    'PSAvoidUsingWriteHost'
    # The engine and the policies use names such as Invoke-CustomPolicy or Get-Settings that callers and custom
    # policies rely on; renaming them would break existing custom policies
    'PSUseSingularNouns'
    # The tool has its own simulation (-WhatIf on Main.ps1) and confirmation, handled by the engine and not by each
    # function. Supporting ShouldProcess in every function is part of turning the tool into a real module
    'PSUseShouldProcessForStateChangingFunctions'
  )
}
