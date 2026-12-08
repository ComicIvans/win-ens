###############################################################################
# Engine.Tests.ps1
# Pester 5+ tests for the manual action list and the exit codes of Main.ps1.
# The functions of Main.ps1 are loaded from its syntax tree, so the script
# itself (elevation, menu...) is not run.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeAll {
  . (Join-Path $PSScriptRoot '..\Modules\Utils.ps1')

  # Defines the given functions of Main.ps1 in this scope
  $mainAst = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot '..\Main.ps1'), [ref]$null, [ref]$null)
  foreach ($name in @('Complete-Execution', 'Show-ManualActions', 'Get-NonCompliantPolicyCount')) {
    $definition = $mainAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }, $true) | Select-Object -First 1
    . ([scriptblock]::Create($definition.Extent.Text))
  }

  function Save-GlobalInfo { }
  function Show-Warning { param($Message, [switch]$NoConsole) }
  function Show-Success { param($Message, [switch]$NoConsole) }
  function Show-Error { param($Message, [switch]$NoConsole) }
  function Set-PendingRestartMarker { param($Path, $ProfileName, $Action) $Script:MarkerWritten = $true }
  function Exit-WithPause { param([int]$Code = 0) throw "EXIT:$Code" }
  function Exit-WithError { param($Message, [int]$Code = 1) throw "EXIT:1" }
  function Write-Host { }

  $pendingRestartPath = Join-Path $TestDrive 'pending-restart.json'

  # Runs Complete-Execution and returns the exit code it would use
  function Get-ExitCode {
    try { Complete-Execution -ProfileName 'Media_Estandar' } catch { if ("$_" -match '^EXIT:(\d+)$') { return [int]$Matches[1] } throw }
    throw 'Complete-Execution did not exit'
  }

  function Reset-Info {
    param([string]$Action, [switch]$Simulate, [int]$PlannedChanges = 0, [int]$AppliedChanges = -1, [int]$NonCompliant = 0)
    $Global:Info = [PSCustomObject]@{
      Action         = $Action
      Error          = ''
      Profile        = [PSCustomObject]@{ Status = 'Completed' }
      WhatIf         = [bool]$Simulate
      ManualActions  = @()
      PlannedChanges = $PlannedChanges
      AppliedChanges = $(if ($AppliedChanges -ge 0) { $AppliedChanges } else { $PlannedChanges })
    }
    $Global:GroupMetaStore = [ordered]@{ G = [PSCustomObject]@{ ShouldExecute = $true; Initialized = $true } }
    $Global:PolicyMetaStore = [ordered]@{ G = [ordered]@{} }
    for ($i = 0; $i -lt $NonCompliant; $i++) { $Global:PolicyMetaStore.G["P$i"] = [PSCustomObject]@{ Initialized = $true; IsValid = $false } }
    $Script:MarkerWritten = $false
  }
}

AfterAll {
  Remove-Variable -Name Info, GroupMetaStore, PolicyMetaStore -Scope Global -ErrorAction SilentlyContinue
}

Describe 'Add-ManualAction' {
  BeforeEach { Reset-Info -Action 'Set' }

  It 'adds each policy once and keeps the latest reason' {
    Add-ManualAction -GroupName 'G' -PolicyName 'P' -Reason 'first'
    Add-ManualAction -GroupName 'G' -PolicyName 'P' -Reason 'second'
    Add-ManualAction -GroupName 'G' -PolicyName 'Q' -Reason 'other'
    @($Global:Info.ManualActions).Count | Should -Be 2
    ($Global:Info.ManualActions | Where-Object { $_.Policy -eq 'P' }).Reason | Should -Be 'second'
  }

  It 'never adds an empty entry' {
    Add-ManualAction -GroupName 'G' -PolicyName 'P' -Reason 'r'
    @($Global:Info.ManualActions | Where-Object { $null -eq $_ }).Count | Should -Be 0
  }
}

Describe 'Exit codes' {
  It 'Test: 0 when everything complies' {
    Reset-Info -Action 'Test'
    Get-ExitCode | Should -Be 0
  }

  It 'Test: 2 when a policy does not comply' {
    Reset-Info -Action 'Test' -NonCompliant 1
    Get-ExitCode | Should -Be 2
  }

  It 'WhatIf: 2 when there are changes to apply, and no restart notice' {
    Reset-Info -Action 'Set' -Simulate -PlannedChanges 3
    Get-ExitCode | Should -Be 2
    $Script:MarkerWritten | Should -BeFalse
  }

  It 'WhatIf: 0 when there is nothing to change' {
    Reset-Info -Action 'Set' -Simulate
    Get-ExitCode | Should -Be 0
  }

  It 'Set: 0 and restart notice when changes were applied' {
    Reset-Info -Action 'Set' -PlannedChanges 3
    Get-ExitCode | Should -Be 0
    $Script:MarkerWritten | Should -BeTrue
  }

  It 'Set: 2 when manual actions are pending' {
    Reset-Info -Action 'Set' -PlannedChanges 3
    Add-ManualAction -GroupName 'G' -PolicyName 'P' -Reason 'r'
    Get-ExitCode | Should -Be 2
  }

  It 'Set: 3 when there were errors' {
    Reset-Info -Action 'Set' -PlannedChanges 3
    $Global:Info.Error = @('error')
    Get-ExitCode | Should -Be 3
  }

  It 'Restore: 3 when some policies could not be restored' {
    Reset-Info -Action 'Restore' -PlannedChanges 3
    Add-ManualAction -GroupName 'G' -PolicyName 'P' -Reason 'r'
    Get-ExitCode | Should -Be 3
  }

  It 'Restore: no restart notice when every value already was the original one' {
    Reset-Info -Action 'Restore' -PlannedChanges 3 -AppliedChanges 0
    Get-ExitCode | Should -Be 0
    $Script:MarkerWritten | Should -BeFalse
  }

  It 'Restore: 0 when everything was restored' {
    Reset-Info -Action 'Restore' -PlannedChanges 3
    Get-ExitCode | Should -Be 0
    $Script:MarkerWritten | Should -BeTrue
  }

  It '1 when the profile did not complete' {
    Reset-Info -Action 'Set'
    $Global:Info.Profile.Status = 'Running'
    Get-ExitCode | Should -Be 1
  }
}
