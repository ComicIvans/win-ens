###############################################################################
# WindowsComponentPolicy.Tests.ps1
# Pester 5+ tests for WindowsComponent policies: Microsoft Store apps
# (provisioned and installed for any user, with the packages that Windows does
# not allow to remove), optional capabilities and the optional features that
# are not in the keep list (also replaced by a PolicyExceptions value), the
# simulation, the backup entry and its JSON round trip, the restore that can
# only report what is missing, and the validation loop.
# Nothing is read from or changed on the computer: the Appx and DISM cmdlets are
# always mocked.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery { . (Join-Path $PSScriptRoot 'TestHelpers.ps1'); Import-WinEnsForTest }

InModuleScope WinEns {
Describe 'Windows component policies' {
  BeforeAll {
    Reset-WinEnsState

    # Stand-ins for the module functions that write to the console, save files or end the execution
    Mock Show-Info { $script:WcTestInfos.Add($Message) }
    Mock Show-Success { $script:WcTestSuccess.Add($Message) }
    Mock Show-Warning { $script:WcTestWarnings.Add($Message) }
    Mock Exit-WithError { $script:WcTestErrors.Add($Message) }
    Mock Save-GlobalInfo { }
    Mock Save-Backup { }
    Mock Show-TableRow { }

    $policyInfo = [PSCustomObject]@{ Name = 'Component_Test' }

    # Metadata of a WindowsComponent policy as the engine loads it
    function New-TestComponentMeta {
      param(
        [string]$Kind = 'AppxPackage',
        [string]$Pattern = '*Xbox*',
        [object]$Expected = 'Absent',
        [string]$Method = '',
        [hashtable]$Extra = @{}
      )
      if (-not $Method) {
        if ($Kind -eq 'OptionalFeature') { $Method = 'KeepOnly' } else { $Method = 'Absent' }
      }
      $meta = [PSCustomObject]@{
        Name = 'Component_Test'; Description = 'Componente de prueba'; Type = 'WindowsComponent'; EnsMeasure = 'op.exp.2'
        Kind = $Kind; ExpectedValue = $Expected; ComparisonMethod = $Method; AccessRisk = 'IrreversibleRemoval'
        CurrentValue = $null; IsValid = $false; Initialized = $false
      }
      if ($Kind -ne 'OptionalFeature') { $meta | Add-Member -NotePropertyName Pattern -NotePropertyValue $Pattern }
      foreach ($key in $Extra.Keys) { $meta | Add-Member -NotePropertyName $key -NotePropertyValue $Extra[$key] -Force }
      return $meta
    }

    function New-TestProvisioned {
      param([string]$Name, [string]$Version = '1.0.0.0')
      return [PSCustomObject]@{ Name = $Name; FullName = "$($Name)_$($Version)_neutral_~_8wekyb3d8bbwe" }
    }

    function New-TestInstalled {
      param([string]$Name, [string]$Version = '1.0.0.0', [bool]$NonRemovable = $false, [string]$SignatureKind = 'Store')
      return [PSCustomObject]@{ Name = $Name; FullName = "$($Name)_$($Version)_x64__8wekyb3d8bbwe"; NonRemovable = $NonRemovable; SignatureKind = $SignatureKind }
    }

    function New-TestState {
      param([string]$Name, [string]$State)
      return [PSCustomObject]@{ Name = $Name; State = $State }
    }

    # The backup file as the restore reads it
    function ConvertTo-TestLoadedBackup {
      param([System.Collections.IDictionary]$Store)
      $json = $Store | ConvertTo-Json -Depth 10
      return (ConvertTo-HashtableRecursive ($json | ConvertFrom-Json))
    }

    function Get-TestManualAction {
      $actions = Get-PropertyValue $script:Info 'ManualActions'
      return , @(@($actions) | Where-Object { $_ -and $_.Policy -eq 'Component_Test' })
    }
  }

  BeforeEach {
    Reset-WinEnsState
    Clear-WindowsComponentCache
    $script:WcTestInfos = New-Object System.Collections.Generic.List[string]
    $script:WcTestSuccess = New-Object System.Collections.Generic.List[string]
    $script:WcTestWarnings = New-Object System.Collections.Generic.List[string]
    $script:WcTestErrors = New-Object System.Collections.Generic.List[string]
    $script:WcTestRemoved = New-Object System.Collections.Generic.List[object]
    $script:WcTestProvisioned = @()
    $script:WcTestInstalled = @()
    $script:WcTestCapabilities = @()
    $script:WcTestFeatures = @()
    $script:Info = [PSCustomObject]@{ Action = 'Set'; WhatIf = $false; AppliedChanges = 0; ManualActions = @() }
    $script:Config = [PSCustomObject]@{ EnforceMinimumPolicyValues = $false }
  }

  AfterAll {
    Clear-WindowsComponentCache
    Reset-WinEnsState
  }

  Describe 'Policy template' {
    It 'exists for the engine, which finds it by the name of the type' {
      $template = Get-Variable -Name 'WindowsComponentPolicyMetaTemplate' -ValueOnly -ErrorAction Stop
      $template.Type | Should -Be 'WindowsComponent'
      @($template.PSObject.Properties.Name) | Should -Not -Contain 'Pattern'
    }

    It 'accepts the definitions of the three kinds' -ForEach @(
      @{ Kind = 'AppxPackage' }
      @{ Kind = 'Capability' }
      @{ Kind = 'OptionalFeature' }
    ) {
      $expected = if ($Kind -eq 'OptionalFeature') { 'SmbDirect' } else { 'Absent' }
      $meta = New-TestComponentMeta -Kind $Kind -Expected $expected
      Test-ObjectStructure -Template $WindowsComponentPolicyMetaTemplate -Target $meta -AllowAdditionalProperties | Should -BeTrue
    }
  }

  Describe 'Invoke-WindowsComponentPolicy' {
    BeforeAll {
      # Readers and removal of the policy type. The cmdlets they call are tested in 'System cmdlets', with their own mocks
      Mock Get-WindowsComponentMissingCommand { , @() }
      Mock Read-WindowsComponentInventory {
        switch ($Kind) {
          'AppxPackage' { return [PSCustomObject]@{ Provisioned = $script:WcTestProvisioned; Installed = $script:WcTestInstalled } }
          'Capability' { return [PSCustomObject]@{ Items = $script:WcTestCapabilities } }
          'OptionalFeature' { return [PSCustomObject]@{ Items = $script:WcTestFeatures } }
        }
      }
      Mock Remove-WindowsComponentItem { $script:WcTestRemoved.Add($Item) }
    }

    Describe 'Definition checks' {
      It 'rejects <Case> without reading the components' -ForEach @(
        @{ Case = 'an unknown kind'; Kind = 'Driver'; Pattern = '*Xbox*'; Method = 'Absent'; Message = '*Kind*' }
        @{ Case = 'a pattern of only wildcards'; Kind = 'AppxPackage'; Pattern = '*'; Method = 'Absent'; Message = '*patrón*' }
        @{ Case = 'an empty pattern'; Kind = 'Capability'; Pattern = ''; Method = 'Absent'; Message = '*patrón*' }
        @{ Case = 'the method of another kind'; Kind = 'AppxPackage'; Pattern = '*Xbox*'; Method = 'KeepOnly'; Message = '*Absent*' }
      ) {
        $meta = New-TestComponentMeta -Kind $Kind -Pattern $Pattern -Method $Method
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        $meta.Initialized | Should -BeFalse
        $script:WcTestErrors.Count | Should -Be 1
        $script:WcTestErrors[0] | Should -BeLike $Message
        Should -Invoke Read-WindowsComponentInventory -Times 0 -Exactly
      }

      It 'rejects an OptionalFeature policy whose method is not KeepOnly' {
        $meta = New-TestComponentMeta -Kind 'OptionalFeature' -Expected 'Absent' -Method 'Absent'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        $meta.Initialized | Should -BeFalse
        $script:WcTestErrors[0] | Should -BeLike '*KeepOnly*'
      }

      It 'rejects an OptionalFeature policy without a keep list nor an exception value' {
        $meta = New-TestComponentMeta -Kind 'OptionalFeature' -Expected $null
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        $meta.Initialized | Should -BeFalse
        $script:WcTestErrors[0] | Should -BeLike '*ExpectedValue*'
      }

      It 'reports the missing cmdlets and leaves the policy unchecked' {
        Mock Get-WindowsComponentMissingCommand { , @('Get-AppxPackage') }
        $meta = New-TestComponentMeta
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        $meta.Initialized | Should -BeFalse
        (Get-PropertyValue $meta 'NotApplicable') | Should -BeNullOrEmpty
        $script:WcTestErrors[0] | Should -BeLike '*Get-AppxPackage*'
        Should -Invoke Read-WindowsComponentInventory -Times 0 -Exactly
      }

      It 'reports an inventory that cannot be read' {
        Mock Read-WindowsComponentInventory { throw 'No se ha podido leer la lista de aplicaciones de Windows (Appx): acceso denegado' }
        $meta = New-TestComponentMeta
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        $meta.Initialized | Should -BeFalse
        $script:WcTestErrors[0] | Should -BeLike '*acceso denegado*'
      }

      It 'refuses every action on a policy that was not initialized' -ForEach @(
        @{ Action = 'Test' }
        @{ Action = 'Backup' }
        @{ Action = 'Set' }
        @{ Action = 'Restore' }
        @{ Action = 'RestorePending' }
        @{ Action = 'Assert' }
      ) {
        $meta = New-TestComponentMeta
        $store = [ordered]@{}
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $store -Action $Action
        $store.Count | Should -Be 0
        Should -Invoke Remove-WindowsComponentItem -Times 0 -Exactly
        Should -Invoke Read-WindowsComponentInventory -Times 0 -Exactly
        Should -Invoke Show-TableRow -Times 0 -Exactly
        $script:WcTestWarnings | Should -Match 'no ha sido inicializada'
      }
    }

    Describe 'AppxPackage' {
      It 'finds the provisioned packages and the packages installed for any user that match the pattern' {
        $script:WcTestProvisioned = @((New-TestProvisioned 'Microsoft.XboxApp'), (New-TestProvisioned 'Microsoft.WindowsCalculator'))
        $script:WcTestInstalled = @((New-TestInstalled 'Microsoft.XboxApp'), (New-TestInstalled 'Microsoft.XboxGamingOverlay'), (New-TestInstalled 'Microsoft.WindowsNotepad'))
        $meta = New-TestComponentMeta -Pattern '*xbox*'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        $meta.Initialized | Should -BeTrue
        $meta.IsValid | Should -BeFalse
        # The same name is listed once, although it is provisioned and installed
        @($meta.CurrentValue) | Should -Be @('Microsoft.XboxApp', 'Microsoft.XboxGamingOverlay')
        $removable = @($meta.RemovableItems)
        $removable.Count | Should -Be 3
        @($removable | Where-Object { $_.Scope -eq 'Provisioned' }).Count | Should -Be 1
        @($removable | Where-Object { $_.Scope -eq 'Installed' }).Count | Should -Be 2
        $script:WcTestErrors | Should -BeNullOrEmpty
      }

      It 'never removes packages that Windows does not allow to remove, and reports them (<Case>)' -ForEach @(
        @{ Case = 'NonRemovable'; NonRemovable = $true; SignatureKind = 'Store' }
        @{ Case = 'signed as part of the system'; NonRemovable = $false; SignatureKind = 'System' }
      ) {
        $script:WcTestInstalled = @((New-TestInstalled 'Microsoft.XboxGameCallableUI' -NonRemovable $NonRemovable -SignatureKind $SignatureKind), (New-TestInstalled 'Microsoft.XboxApp'))
        $meta = New-TestComponentMeta
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        @($meta.CurrentValue) | Should -Be @('Microsoft.XboxApp')
        @($meta.ProtectedItems) | Should -Be @('Microsoft.XboxGameCallableUI')

        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Component_Test = @{} } -Action 'Set'
        Should -Invoke Remove-WindowsComponentItem -Times 1 -Exactly
        @($script:WcTestRemoved | ForEach-Object { $_.Name }) | Should -Be @('Microsoft.XboxApp')
        $script:WcTestWarnings | Should -Match 'Microsoft.XboxGameCallableUI'
      }

      It 'complies when only packages that cannot be removed are present' {
        $script:Info.Action = 'Test'
        $script:WcTestInstalled = @(New-TestInstalled 'Microsoft.XboxGameCallableUI' -NonRemovable $true)
        $meta = New-TestComponentMeta
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        $meta.IsValid | Should -BeTrue
        @($meta.CurrentValue).Count | Should -Be 0
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Test'
        Should -Invoke Show-TableRow -Times 1 -Exactly -ParameterFilter { $ValidValue -and @($CurrentValue).Count -eq 0 -and $ExpectedValue -eq 'Absent' -and $null -ne $PolicyMeta }
        $script:WcTestInfos | Should -Match 'Microsoft.XboxGameCallableUI'
      }

      It 'shows the present packages as the current value in Test' {
        $script:WcTestProvisioned = @(New-TestProvisioned 'Microsoft.XboxApp')
        $meta = New-TestComponentMeta
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Test'
        Should -Invoke Show-TableRow -Times 1 -Exactly -ParameterFilter { -not $ValidValue -and @($CurrentValue) -contains 'Microsoft.XboxApp' }
      }

      It 'removes every present package, provisioned and installed, and reads them again afterwards' {
        $script:WcTestProvisioned = @(New-TestProvisioned 'Microsoft.XboxApp')
        $script:WcTestInstalled = @(New-TestInstalled 'Microsoft.XboxApp')
        $meta = New-TestComponentMeta
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Component_Test = @{} } -Action 'Set'
        Should -Invoke Remove-WindowsComponentItem -Times 1 -Exactly -ParameterFilter { $Item.Scope -eq 'Provisioned' -and $Item.FullName -like 'Microsoft.XboxApp_*neutral*' }
        Should -Invoke Remove-WindowsComponentItem -Times 1 -Exactly -ParameterFilter { $Item.Scope -eq 'Installed' -and $Item.FullName -like 'Microsoft.XboxApp_*x64*' }
        $script:WcTestSuccess | Should -Match 'ajustada'
        $script:WcTestErrors | Should -BeNullOrEmpty
        # A Set does not count as a restored change
        $script:Info.AppliedChanges | Should -Be 0

        # The validation reads the packages again
        $script:WcTestProvisioned = @()
        $script:WcTestInstalled = @()
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        $meta.IsValid | Should -BeTrue
        Should -Invoke Read-WindowsComponentInventory -Times 2 -Exactly
      }

      It 'goes on with the other packages when one cannot be removed, and reports it once' {
        $script:WcTestInstalled = @((New-TestInstalled 'Microsoft.XboxApp'), (New-TestInstalled 'Microsoft.XboxIdentityProvider'), (New-TestInstalled 'Microsoft.XboxSpeechToTextOverlay'))
        Mock Remove-WindowsComponentItem {
          if ($Item.Name -eq 'Microsoft.XboxIdentityProvider') { throw 'Error 0x80073CFA' }
          $script:WcTestRemoved.Add($Item)
        }
        $meta = New-TestComponentMeta
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Component_Test = @{} } -Action 'Set'
        Should -Invoke Remove-WindowsComponentItem -Times 3 -Exactly
        $script:WcTestRemoved.Count | Should -Be 2
        $script:WcTestErrors.Count | Should -Be 1
        $script:WcTestErrors[0] | Should -BeLike '*Microsoft.XboxIdentityProvider*0x80073CFA*'
        $script:WcTestSuccess | Should -BeNullOrEmpty
      }

      It 'skips the packages that an earlier policy of the same execution already removed' {
        $script:WcTestProvisioned = @(New-TestProvisioned 'Microsoft.XboxApp')
        $script:WcTestInstalled = @((New-TestInstalled 'Microsoft.XboxApp'), (New-TestInstalled 'Microsoft.XboxGamingOverlay'))
        # The removal takes the package out of the lists that the next reading returns
        Mock Remove-WindowsComponentItem {
          $script:WcTestRemoved.Add($Item)
          if ($Item.Scope -eq 'Provisioned') { $script:WcTestProvisioned = @($script:WcTestProvisioned | Where-Object { $_.FullName -ne $Item.FullName }) }
          else { $script:WcTestInstalled = @($script:WcTestInstalled | Where-Object { $_.FullName -ne $Item.FullName }) }
        }
        $all = New-TestComponentMeta -Pattern '*Xbox*'
        $app = New-TestComponentMeta -Pattern '*XboxApp*'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $all -Backup @{} -Action 'Initialize'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $app -Backup @{} -Action 'Initialize'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $all -Backup @{ Component_Test = @{} } -Action 'Set'
        Should -Invoke Remove-WindowsComponentItem -Times 3 -Exactly
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $app -Backup @{ Component_Test = @{} } -Action 'Set'
        Should -Invoke Remove-WindowsComponentItem -Times 3 -Exactly
        $script:WcTestErrors | Should -BeNullOrEmpty
        ($script:WcTestSuccess -join "`n") | Should -Match 'ya había eliminado'
      }

      It 'only lists what would be removed in a simulation' {
        $script:Info.WhatIf = $true
        $script:WcTestProvisioned = @(New-TestProvisioned 'Microsoft.XboxApp')
        $script:WcTestInstalled = @(New-TestInstalled 'Microsoft.XboxApp')
        $meta = New-TestComponentMeta
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        # The engine shows the planned changes with the Test action
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Test'
        $script:WcTestInfos | Should -Match 'Simulación: se eliminarían 2'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Component_Test = @{} } -Action 'Set'
        Should -Invoke Remove-WindowsComponentItem -Times 0 -Exactly
        # Pester 6 checks every item of a collection: the messages are joined first
        ($script:WcTestInfos -join "`n") | Should -Match 'No se ha eliminado nada'
        $script:WcTestSuccess | Should -BeNullOrEmpty
      }

      It 'does nothing when the policy already complies' {
        $meta = New-TestComponentMeta
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        $meta.IsValid | Should -BeTrue
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Set'
        Should -Invoke Remove-WindowsComponentItem -Times 0 -Exactly
      }

      It 'reads the packages once for every policy of the execution, and again in a new execution' {
        $script:WcTestInstalled = @((New-TestInstalled 'Microsoft.XboxApp'), (New-TestInstalled 'Microsoft.ZuneMusic'))
        $xbox = New-TestComponentMeta -Pattern '*Xbox*'
        $zune = New-TestComponentMeta -Pattern '*Zune*'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $xbox -Backup @{} -Action 'Initialize'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $zune -Backup @{} -Action 'Initialize'
        @($zune.CurrentValue) | Should -Be @('Microsoft.ZuneMusic')
        Should -Invoke Read-WindowsComponentInventory -Times 1 -Exactly

        $script:Info = [PSCustomObject]@{ Action = 'Test'; WhatIf = $false; AppliedChanges = 0; ManualActions = @() }
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $xbox -Backup @{} -Action 'Initialize'
        Should -Invoke Read-WindowsComponentInventory -Times 2 -Exactly
      }
    }

    Describe 'Capability' {
      It 'only removes installed capabilities that match the pattern' {
        $script:WcTestCapabilities = @(
          (New-TestState 'App.Support.QuickAssist~~~~0.0.1.0' 'Installed')
          (New-TestState 'Media.WindowsMediaPlayer~~~~0.0.12.0' 'Installed')
          (New-TestState 'App.Support.QuickAssist~~~~0.0.2.0' 'NotPresent')
        )
        $meta = New-TestComponentMeta -Kind 'Capability' -Pattern '*QuickAssist*'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        @($meta.CurrentValue) | Should -Be @('App.Support.QuickAssist~~~~0.0.1.0')
        $item = @($meta.RemovableItems)[0]
        $item.Scope | Should -Be 'Capability'
        $item.FullName | Should -Be $item.Name
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Component_Test = @{} } -Action 'Set'
        Should -Invoke Remove-WindowsComponentItem -Times 1 -Exactly -ParameterFilter { $Item.Scope -eq 'Capability' -and $Item.FullName -eq 'App.Support.QuickAssist~~~~0.0.1.0' }
      }

      It 'treats a capability removed and pending a restart as absent' {
        $script:WcTestCapabilities = @(New-TestState 'App.Support.QuickAssist~~~~0.0.1.0' 'UninstallPending')
        $meta = New-TestComponentMeta -Kind 'Capability' -Pattern '*QuickAssist*'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        $meta.IsValid | Should -BeTrue
      }
    }

    Describe 'OptionalFeature' {
      BeforeEach {
        $script:WcTestFeatures = @(
          (New-TestState 'SmbDirect' 'Enabled')
          (New-TestState 'MicrosoftWindowsPowerShellV2' 'Enabled')
          (New-TestState 'SMB1Protocol' 'Enabled')
          (New-TestState 'WorkFolders-Client' 'Disabled')
          (New-TestState 'MediaPlayback' 'DisablePending')
        )
      }

      It 'disables the enabled features that are not in the keep list (case-insensitive)' {
        $meta = New-TestComponentMeta -Kind 'OptionalFeature' -Expected @('smbdirect', 'MICROSOFTWINDOWSPOWERSHELLV2', 'WorkFolders-Client')
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        # A feature disabled and pending a restart is not listed again
        @($meta.CurrentValue) | Should -Be @('SMB1Protocol')
        $meta.IsValid | Should -BeFalse
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Component_Test = @{} } -Action 'Set'
        Should -Invoke Remove-WindowsComponentItem -Times 1 -Exactly -ParameterFilter { $Item.Scope -eq 'Feature' -and $Item.FullName -eq 'SMB1Protocol' }
      }

      It 'shows the keep list as the expected value' {
        $meta = New-TestComponentMeta -Kind 'OptionalFeature' -Expected @('SmbDirect', 'MicrosoftWindowsPowerShellV2', 'SMB1Protocol')
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        $meta.IsValid | Should -BeTrue
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Test'
        Should -Invoke Show-TableRow -Times 1 -Exactly -ParameterFilter { $ValidValue -and ($ExpectedValue -join ',') -eq 'SmbDirect,MicrosoftWindowsPowerShellV2,SMB1Protocol' }
      }

      It 'uses the PolicyExceptions value instead of the keep list (<Case>)' -ForEach @(
        # The engine writes the value of the exception into ExpectedValue; a list of one element arrives unrolled and an
        # empty list arrives as $null
        @{ Case = 'a list'; Value = @('SmbDirect', 'SMB1Protocol'); Expected = @('MicrosoftWindowsPowerShellV2') }
        @{ Case = 'a single feature'; Value = 'SmbDirect'; Expected = @('MicrosoftWindowsPowerShellV2', 'SMB1Protocol') }
        @{ Case = 'an empty list'; Value = $null; Expected = @('SmbDirect', 'MicrosoftWindowsPowerShellV2', 'SMB1Protocol') }
      ) {
        $exception = [PSCustomObject]@{ Justification = 'Sin PowerShell 2.0'; ApprovedBy = 'Responsable'; Date = '2026-12-01'; HasValue = $true; Value = $Value }
        $meta = New-TestComponentMeta -Kind 'OptionalFeature' -Expected $Value -Extra @{ Exception = $exception }
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        $script:WcTestErrors | Should -BeNullOrEmpty
        @($meta.CurrentValue) | Should -Be $Expected
        # The table always receives the keep list as a list
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Test'
        $keepText = @($Value) -join ','
        Should -Invoke Show-TableRow -Times 1 -Exactly -ParameterFilter { $ExpectedValue -is [System.Array] -and ($ExpectedValue -join ',') -eq $keepText }
      }
    }

    Describe 'Backup' {
      It 'stores a format 3 entry with what is going to be removed' {
        $script:WcTestProvisioned = @(New-TestProvisioned 'Microsoft.XboxApp')
        $script:WcTestInstalled = @((New-TestInstalled 'Microsoft.XboxApp'), (New-TestInstalled 'Microsoft.XboxGameCallableUI' -NonRemovable $true))
        $meta = New-TestComponentMeta
        $store = [ordered]@{}
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $store -Action 'Initialize'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $store -Action 'Backup'
        $entry = $store['Component_Test']
        $entry.WinEnsBackupEntry | Should -Be 3
        $entry.Exists | Should -BeTrue
        @($entry.Value).Count | Should -Be 2
        @($entry.Value | ForEach-Object { $_.Scope }) | Should -Be @('Provisioned', 'Installed')
        @($entry.Value | ForEach-Object { $_.Name } | Sort-Object -Unique) | Should -Be @('Microsoft.XboxApp')
        @($entry.Value | Where-Object { $_.FullName -like '*x64*' }).Count | Should -Be 1
        Should -Invoke Save-Backup -Times 1 -Exactly
      }

      It 'keeps the entry after a JSON round trip with <Count> item(s)' -ForEach @(
        @{ Count = 0 }
        @{ Count = 1 }
        @{ Count = 3 }
      ) {
        $names = @('Microsoft.XboxApp', 'Microsoft.XboxGamingOverlay', 'Microsoft.XboxIdentityProvider')
        $script:WcTestInstalled = @($names | Select-Object -First $Count | ForEach-Object { New-TestInstalled $_ })
        $meta = New-TestComponentMeta
        $store = [ordered]@{}
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $store -Action 'Initialize'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $store -Action 'Backup'
        $loaded = ConvertTo-TestLoadedBackup -Store $store
        $entry = ConvertFrom-WindowsComponentBackupEntry -Entry $loaded['Component_Test']
        $entry.Exists | Should -Be ($Count -gt 0)
        @($entry.Items).Count | Should -Be $Count
        (@($entry.Items | ForEach-Object { $_.Name }) -join ',') | Should -Be (@($names | Select-Object -First $Count) -join ',')
        @($entry.Items | Where-Object { $_.Scope -ne 'Installed' }).Count | Should -Be 0
      }

      It 'rejects a backup entry that is not valid (<Case>)' -ForEach @(
        @{ Case = 'a 2.0.0 value'; Entry = 'Absent' }
        @{ Case = 'no Exists'; Entry = @{ WinEnsBackupEntry = 3; Value = @() } }
        @{ Case = 'an unknown scope'; Entry = @{ WinEnsBackupEntry = 3; Exists = $true; Value = @(@{ Scope = 'Driver'; Name = 'X'; FullName = 'X' }) } }
        @{ Case = 'an item without a name'; Entry = @{ WinEnsBackupEntry = 3; Exists = $true; Value = @(@{ Scope = 'Installed'; Name = ''; FullName = 'X' }) } }
        @{ Case = 'present without items'; Entry = @{ WinEnsBackupEntry = 3; Exists = $true; Value = @() } }
        @{ Case = 'absent with items'; Entry = @{ WinEnsBackupEntry = 3; Exists = $false; Value = @(@{ Scope = 'Installed'; Name = 'X'; FullName = 'X' }) } }
        @{ Case = 'a text as the list'; Entry = @{ WinEnsBackupEntry = 3; Exists = $true; Value = 'Microsoft.XboxApp' } }
      ) {
        { ConvertFrom-WindowsComponentBackupEntry -Entry $Entry } | Should -Throw
      }

      It 'accepts a single item that is not inside a list' {
        $entry = ConvertFrom-WindowsComponentBackupEntry -Entry @{ WinEnsBackupEntry = 3; Exists = $true; Value = @{ Scope = 'Feature'; Name = 'SMB1Protocol'; FullName = 'SMB1Protocol' } }
        @($entry.Items).Count | Should -Be 1
        $entry.Items[0].Name | Should -Be 'SMB1Protocol'
      }
    }

    Describe 'Restore' {
      BeforeEach {
        $script:Info.Action = 'Restore'
      }

      It 'reports what was removed and is still missing as one manual action, without reinstalling anything' {
        $store = [ordered]@{ Component_Test = [ordered]@{ WinEnsBackupEntry = 3; Exists = $true; Value = @(
              [ordered]@{ Scope = 'Provisioned'; Name = 'Microsoft.XboxApp'; FullName = 'Microsoft.XboxApp_1.0.0.0_neutral_~_8wekyb3d8bbwe' }
              [ordered]@{ Scope = 'Installed'; Name = 'Microsoft.XboxApp'; FullName = 'Microsoft.XboxApp_1.0.0.0_x64__8wekyb3d8bbwe' }
            ) } }
        $loaded = ConvertTo-TestLoadedBackup -Store $store
        $meta = New-TestComponentMeta
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $loaded -Action 'Initialize'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $loaded -Action 'RestorePending'
        $meta.RestorePending | Should -BeFalse
        $meta.RestoreUnavailable | Should -BeTrue
        $actions = Get-TestManualAction
        $actions.Count | Should -Be 1
        $actions[0].Reason | Should -BeLike 'No reversible*Microsoft Store*Microsoft.XboxApp*'

        # Restoring it anyway changes nothing and reports the same manual action once
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $loaded -Action 'Restore'
        (Get-TestManualAction).Count | Should -Be 1
        $meta.RestoreUnavailable | Should -BeTrue
        $script:Info.AppliedChanges | Should -Be 0
        Should -Invoke Remove-WindowsComponentItem -Times 0 -Exactly
        $script:WcTestErrors | Should -BeNullOrEmpty
      }

      It 'names the place to reinstall a <Kind>' -ForEach @(
        @{ Kind = 'Capability'; Scope = 'Capability'; Name = 'App.Support.QuickAssist~~~~0.0.1.0'; Where = '*Características opcionales*' }
        @{ Kind = 'OptionalFeature'; Scope = 'Feature'; Name = 'SMB1Protocol'; Where = '*Características de Windows*' }
      ) {
        $expected = if ($Kind -eq 'OptionalFeature') { 'SmbDirect' } else { 'Absent' }
        $backup = @{ Component_Test = @{ WinEnsBackupEntry = 3; Exists = $true; Value = @(@{ Scope = $Scope; Name = $Name; FullName = $Name }) } }
        $meta = New-TestComponentMeta -Kind $Kind -Pattern '*QuickAssist*' -Expected $expected
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Initialize'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'RestorePending'
        $actions = Get-TestManualAction
        $actions.Count | Should -Be 1
        $actions[0].Reason | Should -BeLike $Where
        $actions[0].Reason | Should -BeLike "*$Name*"
      }

      It 'plans nothing when everything that was removed is present again (another version from the Store)' {
        $script:WcTestInstalled = @(New-TestInstalled 'Microsoft.XboxApp' -Version '2.0.0.0')
        $backup = @{ Component_Test = @{ WinEnsBackupEntry = 3; Exists = $true; Value = @(@{ Scope = 'Installed'; Name = 'Microsoft.XboxApp'; FullName = 'Microsoft.XboxApp_1.0.0.0_x64__8wekyb3d8bbwe' }) } }
        $meta = New-TestComponentMeta
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Initialize'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'RestorePending'
        $meta.RestorePending | Should -BeFalse
        $meta.RestoreUnavailable | Should -BeFalse
        (Get-TestManualAction).Count | Should -Be 0
      }

      It 'plans nothing when nothing was present when the backup was taken' {
        $backup = @{ Component_Test = @{ WinEnsBackupEntry = 3; Exists = $false; Value = @() } }
        $meta = New-TestComponentMeta
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Initialize'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'RestorePending'
        $meta.RestorePending | Should -BeFalse
        $meta.RestoreUnavailable | Should -BeFalse
        (Get-TestManualAction).Count | Should -Be 0
      }

      It 'reports a backup taken for another kind of component' {
        $backup = @{ Component_Test = @{ WinEnsBackupEntry = 3; Exists = $true; Value = @(@{ Scope = 'Feature'; Name = 'SMB1Protocol'; FullName = 'SMB1Protocol' }) } }
        $meta = New-TestComponentMeta
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Initialize'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'RestorePending'
        $meta.RestoreUnavailable | Should -BeTrue
        (Get-TestManualAction)[0].Reason | Should -BeLike 'La definición de la política ha cambiado*'
      }

      It 'plans and then reports a backup entry that is not valid' {
        $backup = @{ Component_Test = 'Absent' }
        $meta = New-TestComponentMeta
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Initialize'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'RestorePending'
        $meta.RestorePending | Should -BeTrue
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Restore'
        $script:WcTestErrors.Count | Should -Be 1
        $script:WcTestErrors[0] | Should -BeLike '*No se ha podido restaurar*'
        Should -Invoke Remove-WindowsComponentItem -Times 0 -Exactly
      }
    }

    Describe 'Assert' {
      It 'retries the removal when something is still present after the Set' {
        $script:WcTestInstalled = @(New-TestInstalled 'Microsoft.XboxApp')
        $meta = New-TestComponentMeta
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Component_Test = @{} } -Action 'Set'
        # The mocked removal changes nothing: the package is still there
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Component_Test = @{} } -Action 'Assert'
        $script:AnyPolicyNotValidated | Should -BeTrue
        Should -Invoke Remove-WindowsComponentItem -Times 2 -Exactly
      }

      It 'does not retry a policy that complies after the Set' {
        $script:WcTestInstalled = @(New-TestInstalled 'Microsoft.XboxApp')
        $meta = New-TestComponentMeta
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Component_Test = @{} } -Action 'Set'
        $script:WcTestInstalled = @()
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Component_Test = @{} } -Action 'Assert'
        $script:AnyPolicyNotValidated | Should -BeFalse
        Should -Invoke Remove-WindowsComponentItem -Times 1 -Exactly
      }

      It 'never retries a restore, which cannot reinstall anything' {
        $script:Info.Action = 'Restore'
        $backup = @{ Component_Test = @{ WinEnsBackupEntry = 3; Exists = $true; Value = @(@{ Scope = 'Installed'; Name = 'Microsoft.XboxApp'; FullName = 'Microsoft.XboxApp_1.0.0.0_x64__8wekyb3d8bbwe' }) } }
        $meta = New-TestComponentMeta
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Initialize'
        Invoke-WindowsComponentPolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Assert'
        $script:AnyPolicyNotValidated | Should -BeFalse
        Should -Invoke Read-WindowsComponentInventory -Times 1 -Exactly
        Should -Invoke Remove-WindowsComponentItem -Times 0 -Exactly
      }
    }
  }

  Describe 'System cmdlets' {
    It 'reports the commands that are not available' {
      Mock Get-Command { $null } -ParameterFilter { $Name -eq 'Get-AppxPackage' }
      Mock Get-Command { [PSCustomObject]@{ Name = "$Name" } } -ParameterFilter { $Name -ne 'Get-AppxPackage' }
      $missing = Get-WindowsComponentMissingCommand -Kind 'AppxPackage'
      @($missing) | Should -Be @('Get-AppxPackage')
      $missing = Get-WindowsComponentMissingCommand -Kind 'OptionalFeature'
      @($missing).Count | Should -Be 0
    }

    It 'refuses to remove an item of an unknown scope or without a full name' {
      # Neither reaches a cmdlet: the cmdlets are mocked one by one below, when they exist on this computer
      { Remove-WindowsComponentItem -Item ([PSCustomObject]@{ Scope = 'Driver'; Name = 'X'; FullName = 'X' }) } | Should -Throw '*no válido*'
      { Remove-WindowsComponentItem -Item ([PSCustomObject]@{ Scope = 'Installed'; Name = 'X'; FullName = '' }) } | Should -Throw '*no tiene nombre*'
    }

    Describe 'Appx cmdlets' {
      # Evaluated when the tests are discovered: the Appx module may not exist (Windows Server Core, old editions)
      $appxAvailable = @(Get-Command -Name 'Get-AppxPackage', 'Get-AppxProvisionedPackage', 'Remove-AppxPackage', 'Remove-AppxProvisionedPackage' -ErrorAction SilentlyContinue).Count -eq 4

      BeforeAll {
        Mock Get-AppxProvisionedPackage {
          [PSCustomObject]@{ DisplayName = 'Microsoft.XboxApp'; PackageName = 'Microsoft.XboxApp_1.0.0.0_neutral_~_8wekyb3d8bbwe' }
        }
        Mock Get-AppxPackage {
          [PSCustomObject]@{ Name = 'Microsoft.XboxApp'; PackageFullName = 'Microsoft.XboxApp_1.0.0.0_x64__8wekyb3d8bbwe'; NonRemovable = $false; SignatureKind = 'Store' }
          [PSCustomObject]@{ Name = 'Microsoft.XboxGameCallableUI'; PackageFullName = 'Microsoft.XboxGameCallableUI_1000.0.0.0_neutral_neutral_cw5n1h2txyewy'; NonRemovable = $true; SignatureKind = 'System' }
        }
        Mock Remove-AppxProvisionedPackage { }
        Mock Remove-AppxPackage { }
      }

      It 'reads the provisioned packages and the packages of every user' -Skip:(-not $appxAvailable) {
        $inventory = Read-WindowsComponentInventory -Kind 'AppxPackage'
        Should -Invoke Get-AppxProvisionedPackage -Times 1 -Exactly -ParameterFilter { $Online }
        Should -Invoke Get-AppxPackage -Times 1 -Exactly -ParameterFilter { $AllUsers }
        @($inventory.Provisioned).Count | Should -Be 1
        $inventory.Provisioned[0].Name | Should -Be 'Microsoft.XboxApp'
        $inventory.Provisioned[0].FullName | Should -Be 'Microsoft.XboxApp_1.0.0.0_neutral_~_8wekyb3d8bbwe'
        @($inventory.Installed).Count | Should -Be 2
        $inventory.Installed[1].NonRemovable | Should -BeTrue
        $inventory.Installed[1].SignatureKind | Should -Be 'System'
      }

      It 'tolerates packages without the NonRemovable and SignatureKind properties' -Skip:(-not $appxAvailable) {
        Mock Get-AppxPackage { [PSCustomObject]@{ Name = 'Microsoft.XboxApp'; PackageFullName = 'Microsoft.XboxApp_1.0.0.0_x64__8wekyb3d8bbwe' } }
        $inventory = Read-WindowsComponentInventory -Kind 'AppxPackage'
        $inventory.Installed[0].NonRemovable | Should -BeFalse
        $inventory.Installed[0].SignatureKind | Should -Be ''
      }

      It 'explains an error of the Appx cmdlets in Spanish' -Skip:(-not $appxAvailable) {
        Mock Get-AppxPackage { throw 'Operation is not supported on this platform.' }
        { Read-WindowsComponentInventory -Kind 'AppxPackage' } | Should -Throw '*aplicaciones de Windows*Windows PowerShell 5.1*'
      }

      It 'deprovisions a provisioned package' -Skip:(-not $appxAvailable) {
        Remove-WindowsComponentItem -Item ([PSCustomObject]@{ Scope = 'Provisioned'; Name = 'Microsoft.XboxApp'; FullName = 'Microsoft.XboxApp_1.0.0.0_neutral_~_8wekyb3d8bbwe' })
        Should -Invoke Remove-AppxProvisionedPackage -Times 1 -Exactly -ParameterFilter { $Online -and $PackageName -eq 'Microsoft.XboxApp_1.0.0.0_neutral_~_8wekyb3d8bbwe' }
        Should -Invoke Remove-AppxPackage -Times 0 -Exactly
      }

      It 'removes an installed package for every user' -Skip:(-not $appxAvailable) {
        Remove-WindowsComponentItem -Item ([PSCustomObject]@{ Scope = 'Installed'; Name = 'Microsoft.XboxApp'; FullName = 'Microsoft.XboxApp_1.0.0.0_x64__8wekyb3d8bbwe' })
        Should -Invoke Remove-AppxPackage -Times 1 -Exactly -ParameterFilter { $Package -eq 'Microsoft.XboxApp_1.0.0.0_x64__8wekyb3d8bbwe' -and $AllUsers }
        Should -Invoke Remove-AppxProvisionedPackage -Times 0 -Exactly
      }
    }

    Describe 'DISM cmdlets' {
      $dismAvailable = @(Get-Command -Name 'Get-WindowsCapability', 'Remove-WindowsCapability', 'Get-WindowsOptionalFeature', 'Disable-WindowsOptionalFeature' -ErrorAction SilentlyContinue).Count -eq 4

      BeforeAll {
        Mock Get-WindowsCapability {
          [PSCustomObject]@{ Name = 'App.Support.QuickAssist~~~~0.0.1.0'; State = 'Installed' }
        }
        Mock Get-WindowsOptionalFeature {
          [PSCustomObject]@{ FeatureName = 'SMB1Protocol'; State = 'Enabled' }
          [PSCustomObject]@{ FeatureName = 'SmbDirect'; State = 'Disabled' }
        }
        Mock Remove-WindowsCapability { }
        Mock Disable-WindowsOptionalFeature { }
      }

      It 'reads the capabilities of the running system' -Skip:(-not $dismAvailable) {
        $inventory = Read-WindowsComponentInventory -Kind 'Capability'
        Should -Invoke Get-WindowsCapability -Times 1 -Exactly -ParameterFilter { $Online }
        $inventory.Items[0].Name | Should -Be 'App.Support.QuickAssist~~~~0.0.1.0'
        $inventory.Items[0].State | Should -Be 'Installed'
      }

      It 'reads the optional features of the running system' -Skip:(-not $dismAvailable) {
        $inventory = Read-WindowsComponentInventory -Kind 'OptionalFeature'
        Should -Invoke Get-WindowsOptionalFeature -Times 1 -Exactly -ParameterFilter { $Online }
        @($inventory.Items | ForEach-Object { $_.Name }) | Should -Be @('SMB1Protocol', 'SmbDirect')
        $inventory.Items[0].State | Should -Be 'Enabled'
      }

      It 'explains an error of the DISM cmdlets in Spanish' -Skip:(-not $dismAvailable) {
        Mock Get-WindowsOptionalFeature { throw 'Elevation required.' }
        { Read-WindowsComponentInventory -Kind 'OptionalFeature' } | Should -Throw '*características de Windows*'
      }

      It 'removes a capability' -Skip:(-not $dismAvailable) {
        Remove-WindowsComponentItem -Item ([PSCustomObject]@{ Scope = 'Capability'; Name = 'App.Support.QuickAssist~~~~0.0.1.0'; FullName = 'App.Support.QuickAssist~~~~0.0.1.0' })
        Should -Invoke Remove-WindowsCapability -Times 1 -Exactly -ParameterFilter { $Online -and $Name -eq 'App.Support.QuickAssist~~~~0.0.1.0' }
      }

      It 'disables a feature without restarting' -Skip:(-not $dismAvailable) {
        Remove-WindowsComponentItem -Item ([PSCustomObject]@{ Scope = 'Feature'; Name = 'SMB1Protocol'; FullName = 'SMB1Protocol' })
        Should -Invoke Disable-WindowsOptionalFeature -Times 1 -Exactly -ParameterFilter { $Online -and @($FeatureName) -contains 'SMB1Protocol' -and $NoRestart }
      }
    }
  }
}
}
