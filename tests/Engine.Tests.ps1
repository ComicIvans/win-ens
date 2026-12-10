###############################################################################
# Engine.Tests.ps1
# Pester 5+ tests for the manual action list and the exit codes of an
# execution (Complete-Execution, in Cli.ps1 of the module). The end of the
# execution is mocked, so nothing is closed and no process exits.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery { . (Join-Path $PSScriptRoot 'TestHelpers.ps1'); Import-WinEnsForTest }

InModuleScope WinEns {
  BeforeAll {
    Reset-WinEnsState

    Mock Save-GlobalInfo { }
    Mock Show-Info { }
    Mock Show-Warning { }
    Mock Show-Success { }
    Mock Show-Error { }
    Mock Set-PendingRestartMarker { $script:MarkerWritten = $true }
    Mock Exit-WinEnsRun { throw "EXIT:$Code" }
    Mock Exit-WithError { throw 'EXIT:1' }
    Mock Write-Host { }

    # Runs Complete-Execution and returns the exit code it would use
    function Get-ExitCode {
      try { Complete-Execution -ProfileName 'Media_Estandar' } catch { if ("$_" -match '^EXIT:(\d+)$') { return [int]$Matches[1] } throw }
      throw 'Complete-Execution did not exit'
    }

    function Reset-Info {
      param([string]$Action, [switch]$Simulate, [int]$PlannedChanges = 0, [int]$AppliedChanges = -1, [int]$NonCompliant = 0)
      $script:Info = [PSCustomObject]@{
        Action         = $Action
        Error          = ''
        Profile        = [PSCustomObject]@{ Status = 'Completed' }
        WhatIf         = [bool]$Simulate
        ManualActions  = @()
        PlannedChanges = $PlannedChanges
        AppliedChanges = $(if ($AppliedChanges -ge 0) { $AppliedChanges } else { $PlannedChanges })
      }
      $script:Config = $null
      $script:PendingRestartPath = Join-Path $TestDrive 'pending-restart.json'
      $script:Paths.PendingRestart = $script:PendingRestartPath
      $script:GroupMetaStore = [ordered]@{ G = [PSCustomObject]@{ ShouldExecute = $true; Initialized = $true } }
      $script:PolicyMetaStore = [ordered]@{ G = [ordered]@{} }
      for ($i = 0; $i -lt $NonCompliant; $i++) { $script:PolicyMetaStore.G["P$i"] = [PSCustomObject]@{ Initialized = $true; IsValid = $false } }
      $script:MarkerWritten = $false
    }
  }

  AfterAll {
    Reset-WinEnsState
  }

  Describe 'Add-ManualAction' {
    BeforeEach { Reset-Info -Action 'Set' }

    It 'adds each policy once and keeps the latest reason' {
      Add-ManualAction -GroupName 'G' -PolicyName 'P' -Reason 'first'
      Add-ManualAction -GroupName 'G' -PolicyName 'P' -Reason 'second'
      Add-ManualAction -GroupName 'G' -PolicyName 'Q' -Reason 'other'
      @($script:Info.ManualActions).Count | Should -Be 2
      ($script:Info.ManualActions | Where-Object { $_.Policy -eq 'P' }).Reason | Should -Be 'second'
    }

    It 'never adds an empty entry' {
      Add-ManualAction -GroupName 'G' -PolicyName 'P' -Reason 'r'
      @($script:Info.ManualActions | Where-Object { $null -eq $_ }).Count | Should -Be 0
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
      $script:MarkerWritten | Should -BeFalse
    }

    It 'WhatIf: 0 when there is nothing to change' {
      Reset-Info -Action 'Set' -Simulate
      Get-ExitCode | Should -Be 0
    }

    It 'Set: 0 and restart notice when changes were applied' {
      Reset-Info -Action 'Set' -PlannedChanges 3
      Get-ExitCode | Should -Be 0
      $script:MarkerWritten | Should -BeTrue
    }

    It 'Set: 2 when manual actions are pending' {
      Reset-Info -Action 'Set' -PlannedChanges 3
      Add-ManualAction -GroupName 'G' -PolicyName 'P' -Reason 'r'
      Get-ExitCode | Should -Be 2
    }

    It 'Set: 3 when there were errors' {
      Reset-Info -Action 'Set' -PlannedChanges 3
      $script:Info.Error = @('error')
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
      $script:MarkerWritten | Should -BeFalse
    }

    It 'Restore: 0 when everything was restored' {
      Reset-Info -Action 'Restore' -PlannedChanges 3
      Get-ExitCode | Should -Be 0
      $script:MarkerWritten | Should -BeTrue
    }

    It '1 when the profile did not complete' {
      Reset-Info -Action 'Set'
      $script:Info.Profile.Status = 'Running'
      Get-ExitCode | Should -Be 1
    }

    # Phase B (finding 49): a profile that ran to the end with non-fatal errors
    It '<Action>: 3 when the profile completed with errors' -ForEach @(
      @{ Action = 'Set' }
      @{ Action = 'Restore' }
    ) {
      Reset-Info -Action $Action -PlannedChanges 1
      $script:Info.Profile.Status = 'CompletedWithErrors'
      $script:Info.Error = @('Se ha alcanzado el número máximo de iteraciones de validación')
      Get-ExitCode | Should -Be 3
    }

    # Phase B (findings 113 and 128): groups and policies skipped because they are missing from the configuration
    It '<Action>: 2 when policies were skipped because they are missing from the configuration' -ForEach @(
      @{ Action = 'Test' }
      @{ Action = 'Set' }
    ) {
      Reset-Info -Action $Action
      $script:Info | Add-Member -NotePropertyName NotConfigured -NotePropertyValue @('G/New') -Force
      Get-ExitCode | Should -Be 2
    }

    It 'Test: 0 when the only policies that do not comply are justified exceptions or without effect on the computer' {
      Reset-Info -Action 'Test'
      $script:PolicyMetaStore.G['Justified'] = [PSCustomObject]@{ Initialized = $true; IsValid = $false; Exception = [PSCustomObject]@{ Justification = 'j'; HasValue = $false; Value = $null }; NotApplicable = $null }
      $script:PolicyMetaStore.G['Standalone'] = [PSCustomObject]@{ Initialized = $true; IsValid = $false; Exception = $null; NotApplicable = 'Sin efecto en equipo independiente' }
      Get-ExitCode | Should -Be 0
    }

    It 'Test: 2 when an exception with an alternative value does not have that value' {
      Reset-Info -Action 'Test'
      $script:PolicyMetaStore.G['Alternative'] = [PSCustomObject]@{ Initialized = $true; IsValid = $false; Exception = [PSCustomObject]@{ Justification = 'j'; HasValue = $true; Value = 90 }; NotApplicable = $null }
      Get-ExitCode | Should -Be 2
    }
  }
}
