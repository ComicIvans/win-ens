###############################################################################
# ServicePolicy.Tests.ps1
# Pester 5+ tests for service policies: services that are not installed,
# start types stored as text with the delayed start (backup format 3), backups
# of version 2.0.0, AllowedValues, services protected by Windows, the registry
# fallback pending a restart, disabled services that keep running, the
# validation loop and guards over the shipped catalog.
# Nothing is read from or changed on the computer: every system access is mocked.
# Run with: Invoke-Pester -Path .\tests
###############################################################################

BeforeDiscovery { . (Join-Path $PSScriptRoot 'TestHelpers.ps1'); Import-WinEnsForTest }

InModuleScope WinEns {
Describe 'Service policies' {
  BeforeAll {
    Reset-WinEnsState

    # Stand-ins for the module functions that write to the console, save files or end the execution
    Mock Show-Info { }
    Mock Show-Success { $script:SvcTestSuccess.Add($Message) }
    Mock Show-Warning { $script:SvcTestWarnings.Add($Message) }
    Mock Exit-WithError { $script:SvcTestErrors.Add($Message) }
    Mock Save-GlobalInfo { }
    Mock Save-Backup { }
    Mock Show-TableRow { }

    # System access: services, registry and sc.exe
    Mock Get-Service { $null }
    Mock Set-Service { }
    Mock Stop-Service { }
    Mock New-ItemProperty { }
    Mock Test-Path { $true } -ParameterFilter { "$LiteralPath" -like 'HKLM:\SYSTEM\CurrentControlSet\Services\*' }
    Mock Get-ItemPropertyValue { throw 'El registro no se lee en las pruebas.' }

    $policyInfo = [PSCustomObject]@{ Name = 'Service_Test' }

    # Metadata of a service policy as the engine loads it (without the runtime properties added at load time, which
    # the service code must not need)
    function New-TestServiceMeta {
      param(
        [object]$Expected = 'Disabled',
        [hashtable]$Extra = @{}
      )
      $meta = [PSCustomObject]@{
        Name = 'Service_Test'; Description = 'Servicio de prueba'; Type = 'Service'; EnsMeasure = 'op.exp.2'
        ServiceName = 'WinEnsTest'; ExpectedValue = $Expected; CurrentValue = $null; IsValid = $false; Initialized = $false
      }
      foreach ($key in $Extra.Keys) { $meta | Add-Member -NotePropertyName $key -NotePropertyValue $Extra[$key] -Force }
      return $meta
    }

    # Get-Service returns a service with the start type and status kept in these variables
    function Use-TestService {
      param(
        [string]$StartType,
        [string]$Status = 'Stopped',
        [bool]$Delayed = $false,
        [object[]]$Dependents = @()
      )
      $script:SvcTestStart = $StartType
      $script:SvcTestStatus = $Status
      $script:SvcTestDelayed = $Delayed
      $script:SvcTestDependents = $Dependents
      Mock Get-Service {
        [PSCustomObject]@{ Name = 'WinEnsTest'; StartType = $script:SvcTestStart; Status = $script:SvcTestStatus; DependentServices = $script:SvcTestDependents }
      }
    }

    function New-TestBackupEntry {
      param(
        [string]$StartType,
        [bool]$Delayed = $false,
        [string]$ServiceName = 'WinEnsTest',
        [bool]$Exists = $true
      )
      return @{ WinEnsBackupEntry = 3; Value = $StartType; Exists = $Exists; ServiceName = $ServiceName; StartType = $StartType; Delayed = $Delayed }
    }
  }

  BeforeEach {
    Reset-WinEnsState
    $script:SvcTestSuccess = New-Object System.Collections.Generic.List[string]
    $script:SvcTestWarnings = New-Object System.Collections.Generic.List[string]
    $script:SvcTestErrors = New-Object System.Collections.Generic.List[string]
    $script:SvcTestDelayed = $false
    $script:Info = [PSCustomObject]@{ Action = 'Set'; AppliedChanges = 0; ManualActions = @() }
    $script:Config = [PSCustomObject]@{ EnforceMinimumPolicyValues = $false; StopDisabledServices = $false }
    Mock Get-Service { $null }
  }

  AfterAll {
    Reset-WinEnsState
  }

  Describe 'ConvertTo-ServiceStartValue and ConvertTo-ServiceStartName' {
    It 'maps the delayed start name of PowerShell 7 to Automatic' {
      ConvertTo-ServiceStartValue 'AutomaticDelayedStart' | Should -Be 2
    }

    It 'does not fail on the marker of a service that is not installed' {
      ConvertTo-ServiceStartValue 'No instalado' | Should -BeNullOrEmpty
    }

    It 'returns the name of <Value>' -ForEach @(
      @{ Value = 2; Expected = 'Automatic' }
      @{ Value = '3'; Expected = 'Manual' }
      @{ Value = 'Disabled'; Expected = 'Disabled' }
      @{ Value = 'AutomaticDelayedStart'; Expected = 'Automatic' }
    ) {
      ConvertTo-ServiceStartName $Value | Should -Be $Expected
    }

    It 'returns $null for an invalid start type' {
      ConvertTo-ServiceStartName 'Bogus' | Should -BeNullOrEmpty
      ConvertTo-ServiceStartName 7 | Should -BeNullOrEmpty
    }
  }

  Describe 'Service helpers that read or change the computer' {
    It 'turns the delayed start on with sc.exe' {
      $script:SvcTestScArguments = $null
      # Invoke-ServiceControl is mocked, not sc.exe: in Windows PowerShell, Pester would also replace the read-only alias
      # 'sc', which fails when errors stop the execution (as in GitHub Actions)
      Mock Invoke-ServiceControl {
        $script:SvcTestScArguments = @($Arguments)
        # $LASTEXITCODE is global; Set-Variable avoids a $global: reference (PSAvoidGlobalVars)
        Set-Variable -Name LASTEXITCODE -Scope Global -Value 0
      }
      Set-ServiceDelayedAutoStart -ServiceName 'WinEnsTest' -Delayed $true
      Should -Invoke Invoke-ServiceControl -Times 1 -Exactly
      $script:SvcTestScArguments | Should -Be @('config', 'WinEnsTest', 'start=', 'delayed-auto')
    }

    It 'throws when sc.exe fails' {
      Mock Invoke-ServiceControl { Set-Variable -Name LASTEXITCODE -Scope Global -Value 1060; 'El servicio especificado no existe.' }
      { Set-ServiceDelayedAutoStart -ServiceName 'WinEnsTest' -Delayed $false } | Should -Throw '*1060*'
    }

    It 'never calls sc.exe with an invalid service name' {
      Mock Invoke-ServiceControl { Set-Variable -Name LASTEXITCODE -Scope Global -Value 0 }
      { Set-ServiceDelayedAutoStart -ServiceName 'a b' -Delayed $true } | Should -Throw
      Should -Invoke Invoke-ServiceControl -Times 0 -Exactly
    }

    It 'reads the delayed start from the registry' {
      Mock Get-ItemPropertyValue { 1 } -ParameterFilter { $Name -eq 'DelayedAutostart' }
      Get-ServiceDelayedAutoStart -ServiceName 'WinEnsTest' | Should -BeTrue
    }

    It 'treats a delayed start that cannot be read as not delayed' {
      Get-ServiceDelayedAutoStart -ServiceName 'WinEnsTest' | Should -BeFalse
    }

    It 'reads the start type from the registry' {
      Mock Get-ItemPropertyValue { 4 } -ParameterFilter { $Name -eq 'Start' }
      Get-ServiceRegistryStart -ServiceName 'WinEnsTest' | Should -Be 4
    }

    It 'returns $null when the start type cannot be read' {
      Get-ServiceRegistryStart -ServiceName 'WinEnsTest' | Should -BeNullOrEmpty
    }
  }

  Describe 'Invoke-ServicePolicy' {
    BeforeAll {
      # The helpers that read or change the computer are tested above
      Mock Get-ServiceDelayedAutoStart { $script:SvcTestDelayed }
      Mock Get-ServiceRegistryStart { $null }
      Mock Set-ServiceDelayedAutoStart { }
    }

    Describe 'Service that is not installed' {
      It 'is reported as not applicable and compliant when the expected start type is <Expected>' -ForEach @(
        @{ Expected = 'Disabled' }
        @{ Expected = 'Manual' }
        @{ Expected = 'Automatic' }
      ) {
        $meta = New-TestServiceMeta -Expected $Expected
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        $meta.Initialized | Should -BeTrue
        $meta.IsValid | Should -BeTrue
        $meta.CurrentValue | Should -Be 'No instalado'
        $meta.ServiceInstalled | Should -BeFalse
        $meta.NotApplicable | Should -Not -BeNullOrEmpty
      }

      It 'shows a row in Test, instead of being omitted' {
        $meta = New-TestServiceMeta
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Test'
        Should -Invoke Show-TableRow -Times 1 -Exactly -ParameterFilter { $CurrentValue -eq 'No instalado' -and $ValidValue -and $null -ne $PolicyMeta }
      }

      It 'is neither backed up nor changed' {
        $meta = New-TestServiceMeta -Expected 'Automatic'
        $backup = [ordered]@{}
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Backup'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Set'
        $backup.Count | Should -Be 0
        Should -Invoke Save-Backup -Times 0 -Exactly
        Should -Invoke Set-Service -Times 0 -Exactly
        Should -Invoke New-ItemProperty -Times 0 -Exactly
        $script:SvcTestErrors | Should -BeNullOrEmpty
      }

      It 'turns a value of the backup into a manual action when restoring' {
        $script:Info.Action = 'Restore'
        $meta = New-TestServiceMeta
        $backup = @{ Service_Test = (New-TestBackupEntry -StartType 'Manual') }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'RestorePending'
        $meta.RestorePending | Should -BeFalse
        $meta.RestoreUnavailable | Should -BeTrue
        @($script:Info.ManualActions | Where-Object { $_.Policy -eq 'Service_Test' -and $_.Reason -match 'no está instalado' }).Count | Should -Be 1

        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Restore'
        Should -Invoke Set-Service -Times 0 -Exactly
        Should -Invoke New-ItemProperty -Times 0 -Exactly
      }

      It 'turns a 2.0.0 backup value into a manual action too' {
        $script:Info.Action = 'Restore'
        $meta = New-TestServiceMeta
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Service_Test = 3 } -Action 'RestorePending'
        $meta.RestoreUnavailable | Should -BeTrue
        @($script:Info.ManualActions | Where-Object { $_.Policy -eq 'Service_Test' }).Count | Should -Be 1
      }

      It 'plans nothing when the service was not installed when the backup was taken either' {
        $script:Info.Action = 'Restore'
        $meta = New-TestServiceMeta
        $backup = @{ Service_Test = @{ WinEnsBackupEntry = 3; Value = $null; Exists = $false; ServiceName = 'WinEnsTest'; StartType = $null; Delayed = $null } }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'RestorePending'
        $meta.RestorePending | Should -BeFalse
        $meta.RestoreUnavailable | Should -BeFalse
        @($script:Info.ManualActions | Where-Object { $_ }).Count | Should -Be 0
      }

      It 'is not retried by the validation loop' {
        $meta = New-TestServiceMeta -Expected 'Automatic'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Assert'
        $script:AnyPolicyNotValidated | Should -BeFalse
        Should -Invoke Set-Service -Times 0 -Exactly
      }
    }

    Describe 'Initialize' {
      It 'keeps the start type as text and reads the delayed start of automatic services' {
        Use-TestService -StartType 'Automatic' -Delayed $true
        $meta = New-TestServiceMeta -Expected 'Automatic'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        $meta.CurrentValue | Should -BeOfType [string]
        $meta.CurrentValue | Should -Be 'Automatic'
        $meta.CurrentDelayed | Should -BeTrue
        $meta.ServiceInstalled | Should -BeTrue
        $meta.IsValid | Should -BeTrue
      }

      It 'does not read the delayed start of services that are not automatic' {
        Use-TestService -StartType 'Manual'
        $meta = New-TestServiceMeta
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        $meta.IsValid | Should -BeFalse
        $meta.CurrentDelayed | Should -BeFalse
        Should -Invoke Get-ServiceDelayedAutoStart -Times 0 -Exactly
      }

      It 'reads the registry start type after the registry fallback, which waits for a restart' {
        Use-TestService -StartType 'Manual'
        Mock Get-ServiceRegistryStart { 4 }
        $meta = New-TestServiceMeta -Extra @{ PendingReboot = $true }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        $meta.CurrentValue | Should -Be 'Disabled'
        $meta.IsValid | Should -BeTrue
      }
    }

    Describe 'AllowedValues' {
      It 'returns <Expected> for <Current> when Manual and Automatic are allowed' -ForEach @(
        @{ Current = 'Manual'; Expected = $true }
        @{ Current = 'Automatic'; Expected = $true }
        @{ Current = 'Disabled'; Expected = $false }
      ) {
        Use-TestService -StartType $Current
        $meta = New-TestServiceMeta -Expected 'Automatic' -Extra @{ AllowedValues = @('Manual', 'Automatic') }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        $meta.IsValid | Should -Be $Expected
      }

      It 'only accepts the expected value with EnforceMinimumPolicyValues' {
        $script:Config.EnforceMinimumPolicyValues = $true
        Use-TestService -StartType 'Manual'
        $meta = New-TestServiceMeta -Expected 'Automatic' -Extra @{ AllowedValues = @('Manual', 'Automatic') }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        $meta.IsValid | Should -BeFalse
      }

      It 'applies the expected value when the start type is not allowed' {
        Use-TestService -StartType 'Disabled'
        $meta = New-TestServiceMeta -Expected 'Automatic' -Extra @{ AllowedValues = @('Manual', 'Automatic') }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Set'
        Should -Invoke Set-Service -Times 1 -Exactly -ParameterFilter { "$StartupType" -eq 'Automatic' }
      }

      It 'reports a list with an invalid start type' {
        Use-TestService -StartType 'Manual'
        $meta = New-TestServiceMeta -Expected 'Manual' -Extra @{ AllowedValues = @('Manual', 'Bogus') }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        $script:SvcTestErrors | Should -Match 'no válido'
        $meta.Initialized | Should -BeFalse
      }
    }

    Describe 'Backup' {
      It 'stores a format 3 entry with the start type as text and the delayed start' {
        Use-TestService -StartType 'Automatic' -Delayed $true
        $meta = New-TestServiceMeta -Expected 'Disabled'
        $backup = [ordered]@{}
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Backup'
        $entry = $backup['Service_Test']
        $entry.WinEnsBackupEntry | Should -Be 3
        $entry.Value | Should -Be 'Automatic'
        $entry.StartType | Should -Be 'Automatic'
        $entry.Delayed | Should -BeTrue
        $entry.Exists | Should -BeTrue
        $entry.ServiceName | Should -Be 'WinEnsTest'
        Should -Invoke Save-Backup -Times 1 -Exactly
      }
    }

    Describe 'Restore' {
      BeforeEach {
        $script:Info.Action = 'Restore'
      }

      It 'restores <Case> after a JSON round trip of the backup' -ForEach @(
        @{ Case = 'an automatic service with a delayed start'; Saved = 'Automatic'; SavedDelayed = $true; Now = 'Disabled'; DelayedCalls = 1 }
        @{ Case = 'an automatic service'; Saved = 'Automatic'; SavedDelayed = $false; Now = 'Disabled'; DelayedCalls = 0 }
        @{ Case = 'a manual service'; Saved = 'Manual'; SavedDelayed = $false; Now = 'Disabled'; DelayedCalls = 0 }
        @{ Case = 'a disabled service'; Saved = 'Disabled'; SavedDelayed = $false; Now = 'Manual'; DelayedCalls = 0 }
      ) {
        # Backup taken by a Set
        Use-TestService -StartType $Saved -Delayed $SavedDelayed
        $setMeta = New-TestServiceMeta
        $backup = [ordered]@{}
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $setMeta -Backup $backup -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $setMeta -Backup $backup -Action 'Backup'

        # The same file, read back as the restore reads it
        $json = $backup | ConvertTo-Json -Depth 10
        $loaded = ConvertTo-HashtableRecursive ($json | ConvertFrom-Json)

        Use-TestService -StartType $Now -Delayed $false
        $meta = New-TestServiceMeta
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $loaded -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $loaded -Action 'RestorePending'
        $meta.RestorePending | Should -BeTrue
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $loaded -Action 'Restore'

        Should -Invoke Set-Service -Times 1 -Exactly -ParameterFilter { $Name -eq 'WinEnsTest' -and "$StartupType" -eq $Saved }
        Should -Invoke Set-ServiceDelayedAutoStart -Times $DelayedCalls -Exactly
        $script:Info.AppliedChanges | Should -Be 1
        $script:SvcTestErrors | Should -BeNullOrEmpty
      }

      It 'plans a restore when only the delayed start differs' {
        Use-TestService -StartType 'Automatic' -Delayed $false
        $meta = New-TestServiceMeta
        $backup = @{ Service_Test = (New-TestBackupEntry -StartType 'Automatic' -Delayed $true) }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'RestorePending'
        $meta.RestorePending | Should -BeTrue
      }

      It 'does not plan a service that already has the value of the backup' {
        Use-TestService -StartType 'Manual'
        $meta = New-TestServiceMeta
        $backup = @{ Service_Test = (New-TestBackupEntry -StartType 'Manual') }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'RestorePending'
        $meta.RestorePending | Should -BeFalse
        $meta.RestoreUnavailable | Should -BeFalse
      }

      It 'still restores 2.0.0 backups (<Case>)' -ForEach @(
        @{ Case = 'start type as a number'; Saved = 3 }
        @{ Case = 'start type as a name'; Saved = 'Manual' }
      ) {
        Use-TestService -StartType 'Disabled'
        $meta = New-TestServiceMeta
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Service_Test = $Saved } -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Service_Test = $Saved } -Action 'Restore'
        Should -Invoke Set-Service -Times 1 -Exactly -ParameterFilter { "$StartupType" -eq 'Manual' }
        Should -Invoke Set-ServiceDelayedAutoStart -Times 0 -Exactly
        $script:SvcTestSuccess | Should -Match 'restaurada'
      }

      It 'never writes to another service when the definition of the policy changed' {
        Use-TestService -StartType 'Disabled'
        $meta = New-TestServiceMeta
        $backup = @{ Service_Test = (New-TestBackupEntry -StartType 'Manual' -ServiceName 'OldService') }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'RestorePending'
        $meta.RestoreUnavailable | Should -BeTrue
        $meta.RestorePending | Should -BeFalse
        @($script:Info.ManualActions | Where-Object { $_.Reason -like 'La definición de la política ha cambiado desde la copia*' }).Count | Should -Be 1

        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Restore'
        Should -Invoke Set-Service -Times 0 -Exactly
        Should -Invoke New-ItemProperty -Times 0 -Exactly
      }

      It 'plans and then reports an invalid format 3 entry' {
        Use-TestService -StartType 'Disabled'
        $meta = New-TestServiceMeta
        $backup = @{ Service_Test = @{ WinEnsBackupEntry = 3; Value = 'Bogus'; Exists = $true; ServiceName = 'WinEnsTest'; StartType = 'Bogus'; Delayed = $false } }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'RestorePending'
        $meta.RestorePending | Should -BeTrue
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Restore'
        $script:SvcTestErrors | Should -Match 'no válido'
        Should -Invoke Set-Service -Times 0 -Exactly
      }
    }

    Describe 'Set-Service failures' {
      BeforeEach {
        Use-TestService -StartType 'Manual'
        $meta = New-TestServiceMeta -Expected 'Disabled'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
      }

      It 'does not touch the registry of a service protected by Windows and reports a manual action' {
        Mock Set-Service { throw [System.InvalidOperationException]::new('Acceso denegado', [System.ComponentModel.Win32Exception]::new(5)) }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Service_Test = 'Manual' } -Action 'Set'
        Should -Invoke New-ItemProperty -Times 0 -Exactly
        $script:SvcTestErrors | Should -BeNullOrEmpty
        $script:SvcTestSuccess | Should -BeNullOrEmpty
        $meta.ServiceProtected | Should -BeTrue
        @($script:Info.ManualActions | Where-Object { $_.Policy -eq 'Service_Test' -and $_.Reason -match 'protegido' }).Count | Should -Be 1

        # The validation loop does not retry it, so it cannot end with an error
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Service_Test = 'Manual' } -Action 'Assert'
        $script:AnyPolicyNotValidated | Should -BeFalse
        Should -Invoke Set-Service -Times 1 -Exactly
      }

      It 'treats a protected service the same way when restoring' {
        $script:Info.Action = 'Restore'
        Mock Set-Service { throw [System.InvalidOperationException]::new('Acceso denegado', [System.ComponentModel.Win32Exception]::new(5)) }
        Use-TestService -StartType 'Disabled'
        $restoreMeta = New-TestServiceMeta
        $backup = @{ Service_Test = (New-TestBackupEntry -StartType 'Manual') }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $restoreMeta -Backup $backup -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $restoreMeta -Backup $backup -Action 'Restore'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $restoreMeta -Backup $backup -Action 'Assert'
        Should -Invoke New-ItemProperty -Times 0 -Exactly
        $script:AnyPolicyNotValidated | Should -BeFalse
        @($script:Info.ManualActions | Where-Object { $_.Policy -eq 'Service_Test' }).Count | Should -Be 1
      }

      It 'writes the registry for other failures and waits for a restart' {
        Mock Set-Service { throw 'El servicio no responde.' }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Service_Test = 'Manual' } -Action 'Set'
        Should -Invoke New-ItemProperty -Times 1 -Exactly -ParameterFilter { $Name -eq 'Start' -and $Value -eq 4 }
        $meta.PendingReboot | Should -BeTrue
        $script:SvcTestWarnings | Should -Match 'pendiente de reinicio'
        $script:SvcTestSuccess | Should -BeNullOrEmpty
        $script:SvcTestErrors | Should -BeNullOrEmpty

        # The service control manager still reports Manual; the registry holds the value effective after the restart
        Mock Get-ServiceRegistryStart { 4 }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Service_Test = 'Manual' } -Action 'Assert'
        $script:AnyPolicyNotValidated | Should -BeFalse
        Should -Invoke Set-Service -Times 1 -Exactly
      }

      It 'ends with an error when the registry cannot be written either' {
        Mock Set-Service { throw 'El servicio no responde.' }
        Mock New-ItemProperty { throw 'Acceso al registro denegado.' }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Service_Test = 'Manual' } -Action 'Set'
        $script:SvcTestErrors.Count | Should -Be 1
        (Get-PropertyValue $meta 'PendingReboot') | Should -Not -BeTrue
      }

      It 'detects access denied: <Case>' -ForEach @(
        @{ Case = 'Win32 error 5 as inner exception'; Kind = 'Win32Inner'; Expected = $true }
        @{ Case = 'UnauthorizedAccessException'; Kind = 'Unauthorized'; Expected = $true }
        @{ Case = 'Win32 error 1061 (service cannot accept control)'; Kind = 'Win32Other'; Expected = $false }
        @{ Case = 'plain error'; Kind = 'Plain'; Expected = $false }
      ) {
        $exception = switch ($Kind) {
          'Win32Inner' { [System.InvalidOperationException]::new('x', [System.ComponentModel.Win32Exception]::new(5)) }
          'Unauthorized' { [System.UnauthorizedAccessException]::new('x') }
          'Win32Other' { [System.InvalidOperationException]::new('x', [System.ComponentModel.Win32Exception]::new(1061)) }
          'Plain' { [System.Exception]::new('x') }
        }
        $record = [System.Management.Automation.ErrorRecord]::new($exception, 'Test', [System.Management.Automation.ErrorCategory]::NotSpecified, $null)
        Test-ServiceAccessDenied -ErrorRecord $record | Should -Be $Expected
      }
    }

    Describe 'Disabled services that are still running' {
      It 'are listed as pending a restart when StopDisabledServices is off' {
        Use-TestService -StartType 'Manual' -Status 'Running'
        $meta = New-TestServiceMeta -Expected 'Disabled'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Set'
        Should -Invoke Stop-Service -Times 0 -Exactly
        $script:Info.ServicesPendingRestart | Should -Contain 'WinEnsTest'
        $script:SvcTestWarnings | Should -Match 'sigue en ejecución'
      }

      It 'are listed once each, as a flat list of names' {
        Add-ServicePendingRestart -ServiceName 'A'
        Add-ServicePendingRestart -ServiceName 'B'
        Add-ServicePendingRestart -ServiceName 'A'
        $pending = Get-PropertyValue $script:Info 'ServicesPendingRestart'
        @($pending).Count | Should -Be 2
        @($pending | ForEach-Object { $_.GetType().Name } | Sort-Object -Unique) | Should -Be @('String')
        ($pending -join ',') | Should -Be 'A,B'
      }

      It 'are stopped when StopDisabledServices is on, with a warning about their dependents' {
        $script:Config.StopDisabledServices = $true
        Use-TestService -StartType 'Manual' -Status 'Running' -Dependents @([PSCustomObject]@{ Name = 'WinEnsDependent'; Status = 'Running' })
        $meta = New-TestServiceMeta -Expected 'Disabled'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Set'
        Should -Invoke Stop-Service -Times 1 -Exactly -ParameterFilter { $Name -contains 'WinEnsTest' -and $Force }
        $script:SvcTestWarnings | Should -Match 'WinEnsDependent'
        (Get-PropertyValue $script:Info 'ServicesPendingRestart') | Should -BeNullOrEmpty
      }

      It 'only warn when they cannot be stopped' {
        $script:Config.StopDisabledServices = $true
        Mock Stop-Service { throw 'No se puede detener el servicio.' }
        Use-TestService -StartType 'Manual' -Status 'Running'
        $meta = New-TestServiceMeta -Expected 'Disabled'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Set'
        $script:SvcTestErrors | Should -BeNullOrEmpty
        $script:Info.ServicesPendingRestart | Should -Contain 'WinEnsTest'
      }

      It 'are not stopped when the policy sets another start type' {
        $script:Config.StopDisabledServices = $true
        Use-TestService -StartType 'Disabled' -Status 'Running'
        $meta = New-TestServiceMeta -Expected 'Manual'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{} -Action 'Set'
        Should -Invoke Set-Service -Times 1 -Exactly
        Should -Invoke Stop-Service -Times 0 -Exactly
      }
    }

    Describe 'Policy exceptions' {
      It 'neither applies nor retries a justified exception without a value' {
        Use-TestService -StartType 'Manual'
        $exception = [PSCustomObject]@{ Justification = 'Necesario para la aplicación X'; ApprovedBy = 'Responsable'; Date = '2026-01-15'; HasValue = $false; Value = $null }
        $meta = New-TestServiceMeta -Expected 'Disabled' -Extra @{ Exception = $exception }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Service_Test = 'Manual' } -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Service_Test = 'Manual' } -Action 'Set'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Service_Test = 'Manual' } -Action 'Assert'
        Should -Invoke Set-Service -Times 0 -Exactly
        $script:AnyPolicyNotValidated | Should -BeFalse
      }

      It 'does not restore a justified exception, nor report it as a manual action' {
        $script:Info.Action = 'Restore'
        Use-TestService -StartType 'Manual'
        $exception = [PSCustomObject]@{ Justification = 'Necesario para la aplicación X'; ApprovedBy = ''; Date = '2026-01-15'; HasValue = $false; Value = $null }
        $meta = New-TestServiceMeta -Extra @{ Exception = $exception }
        $backup = @{ Service_Test = (New-TestBackupEntry -StartType 'Disabled') }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'RestorePending'
        $meta.RestorePending | Should -BeFalse
        @($script:Info.ManualActions | Where-Object { $_ }).Count | Should -Be 0
      }

      It 'applies the alternative value of an exception (already set as ExpectedValue at load time)' {
        Use-TestService -StartType 'Disabled'
        $exception = [PSCustomObject]@{ Justification = 'Uso interno'; ApprovedBy = ''; Date = '2026-01-15'; HasValue = $true; Value = 'Manual' }
        $meta = New-TestServiceMeta -Expected 'Manual' -Extra @{ Exception = $exception }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Service_Test = 'Disabled' } -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Service_Test = 'Disabled' } -Action 'Set'
        Should -Invoke Set-Service -Times 1 -Exactly -ParameterFilter { "$StartupType" -eq 'Manual' }
      }
    }

    Describe 'Assert' {
      It 'retries and flags the validation when a Set did not apply' {
        Use-TestService -StartType 'Manual'
        $meta = New-TestServiceMeta -Expected 'Disabled'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Service_Test = 'Manual' } -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Service_Test = 'Manual' } -Action 'Assert'
        $script:AnyPolicyNotValidated | Should -BeTrue
        Should -Invoke Set-Service -Times 1 -Exactly -ParameterFilter { "$StartupType" -eq 'Disabled' }
      }

      It 'flags a restore that did not apply (<Case>)' -ForEach @(
        @{ Case = '2.0.0 backup'; Format3 = $false }
        @{ Case = 'format 3 backup'; Format3 = $true }
      ) {
        $script:Info.Action = 'Restore'
        Use-TestService -StartType 'Disabled'
        $saved = if ($Format3) { New-TestBackupEntry -StartType 'Manual' } else { 'Manual' }
        $meta = New-TestServiceMeta
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Service_Test = $saved } -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup @{ Service_Test = $saved } -Action 'Assert'
        $script:AnyPolicyNotValidated | Should -BeTrue
        Should -Invoke Set-Service -Times 1 -Exactly -ParameterFilter { "$StartupType" -eq 'Manual' }
      }

      It 'accepts a restored value' {
        $script:Info.Action = 'Restore'
        Use-TestService -StartType 'Manual'
        $meta = New-TestServiceMeta
        $backup = @{ Service_Test = (New-TestBackupEntry -StartType 'Manual') }
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Initialize'
        Invoke-ServicePolicy -GroupName 'G' -PolicyInfo $policyInfo -PolicyMeta $meta -Backup $backup -Action 'Assert'
        $script:AnyPolicyNotValidated | Should -BeFalse
        Should -Invoke Set-Service -Times 0 -Exactly
      }
    }
  }

  Describe 'Shipped service policies' {
    BeforeAll {
      $repoRoot = Get-WinEnsRoot
      # Data policies of the shared catalog and of the profiles (Service and Registry policies are .psd1 files)
      $script:SvcGuardPolicies = @(Get-ChildItem -Path (Join-Path $repoRoot 'Policies'), (Join-Path $repoRoot 'Profiles') -Recurse -File |
          Where-Object { $_.Extension -eq '.psd1' } | ForEach-Object {
            [PSCustomObject]@{ File = $_.FullName.Substring($repoRoot.Length + 1); Meta = (Import-PolicyDefinition -Path $_.FullName) }
          } | Where-Object { $_.Meta })

      # Every start type a policy can apply or accept
      function Get-TestPolicyStartValues {
        param([PSCustomObject]$Meta)
        # Get-PropertyValue returns an array as one object: it is assigned first, then enumerated
        $allowed = Get-PropertyValue $Meta 'AllowedValues'
        $values = @($Meta.ExpectedValue) + @($allowed)
        return @($values | Where-Object { $null -ne $_ } | ForEach-Object { ConvertTo-ServiceStartValue $_ })
      }
    }

    It 'loads the service policies' {
      @($script:SvcGuardPolicies | Where-Object { $_.Meta.Type -eq 'Service' }).Count | Should -BeGreaterThan 50
    }

    It 'never disable the services that Windows security, logon and the tool need' {
      # Defender, firewall, event log, updates, WMI, RPC, scheduler, UAC elevation (Appinfo) and the text input
      # service, without which the logon screen does not accept input
      $neverDisabled = @('WinDefend', 'SecurityHealthService', 'Sense', 'WdNisSvc', 'wscsvc', 'mpssvc', 'EventLog', 'wuauserv',
        'CryptSvc', 'Winmgmt', 'RpcSs', 'BFE', 'Appinfo', 'Schedule', 'TextInputManagementService')
      $failures = $script:SvcGuardPolicies | Where-Object { $_.Meta.Type -eq 'Service' -and $_.Meta.ServiceName -in $neverDisabled } |
        Where-Object { (Get-TestPolicyStartValues -Meta $_.Meta) -contains 4 } | ForEach-Object { "$($_.File): $($_.Meta.ServiceName)" }
      $failures | Should -BeNullOrEmpty
    }

    It 'never set to Manual the critical services that start automatically by default' {
      $automaticByDefault = @('WinDefend', 'wscsvc', 'mpssvc', 'EventLog', 'CryptSvc', 'Winmgmt', 'RpcSs', 'BFE', 'Schedule')
      $failures = $script:SvcGuardPolicies | Where-Object { $_.Meta.Type -eq 'Service' -and $_.Meta.ServiceName -in $automaticByDefault } |
        Where-Object { (Get-TestPolicyStartValues -Meta $_.Meta) -contains 3 } | ForEach-Object { "$($_.File): $($_.Meta.ServiceName)" }
      $failures | Should -BeNullOrEmpty
    }

    It 'do not change the PowerShell execution policy nor restrict software (SRP, AppLocker)' {
      $failures = $script:SvcGuardPolicies | Where-Object { $_.Meta.Type -eq 'Registry' } | Where-Object {
        $path = "$(Get-PropertyValue $_.Meta 'Path')"
        $property = "$(Get-PropertyValue $_.Meta 'Property')"
        $path -match '\\Policies\\Microsoft\\Windows\\(SrpV2|Safer)(\\|$)' -or
        ($path -match '\\Policies\\Microsoft\\Windows\\PowerShell\\?$' -and $property -in @('ExecutionPolicy', 'EnableScripts'))
      } | ForEach-Object { "$($_.File): $(Get-PropertyValue $_.Meta 'Path')\$(Get-PropertyValue $_.Meta 'Property')" }
      $failures | Should -BeNullOrEmpty
    }
  }
}
}
